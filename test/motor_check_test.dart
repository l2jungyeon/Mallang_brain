import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';
import 'package:mallang_brain/features/screening/domain/motor_check.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_drawing_controller.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_input_view.dart';
import 'package:mallang_brain/app/design.dart';

import 'text_finder.dart';

class FakeCdtClock implements CdtClock {
  int now = 0;
  @override
  int get elapsedMs => now;
  @override
  void stop() {}
}

List<MotorPoint> circle({
  double cx = 160,
  double cy = 160,
  double r = 108.8,
  double tremor = 0,
  int n = 120,
}) => [
  for (var i = 0; i <= n; i++)
    () {
      final a = i / n * 2 * math.pi;
      final wobble = tremor * math.sin(i * 2.6);
      return MotorPoint(
        cx + (r + wobble) * math.cos(a),
        cy + (r + wobble) * math.sin(a),
        i * 16,
      );
    }(),
];

List<MotorPoint> line({double tremor = 0, int n = 60}) => [
  for (var i = 0; i <= n; i++)
    MotorPoint(
      38.4 + (281.6 - 38.4) * i / n,
      160 + tremor * math.sin(i * 2.6),
      i * 16,
    ),
];

/// 컨트롤러에 흔적을 손가락 입력처럼 넣는다.
void trace(
  CdtDrawingController c,
  FakeCdtClock clock,
  List<MotorPoint> points,
) {
  for (var i = 0; i < points.length; i++) {
    clock.now += 16;
    c.practicePointer(
      event: i == 0
          ? CdtPointerEvent.down
          : i == points.length - 1
          ? CdtPointerEvent.up
          : CdtPointerEvent.move,
      pointerId: 1,
      x: points[i].x,
      y: points[i].y,
    );
  }
}

void main() {
  test('smooth circle and line pass; tremor and off-guide traces fail', () {
    final smooth = scoreCircleTrace(circle(), cx: 160, cy: 160, radius: 108.8);
    expect(tracePasses(smooth, circle: true), isTrue);
    expect(smooth.coverage, greaterThan(0.95));

    final shaky = scoreCircleTrace(
      circle(tremor: 9),
      cx: 160,
      cy: 160,
      radius: 108.8,
    );
    expect(shaky.jitter, greaterThan(MotorPolicy.maxJitter));
    expect(tracePasses(shaky, circle: true), isFalse);

    final half = scoreCircleTrace(
      circle().sublist(0, 50),
      cx: 160,
      cy: 160,
      radius: 108.8,
    );
    expect(half.coverage, lessThan(MotorPolicy.minCoverage));

    final straight = scoreLineTrace(
      line(),
      ax: 38.4,
      ay: 160,
      bx: 281.6,
      by: 160,
    );
    expect(tracePasses(straight, circle: false), isTrue);
    final offGuide = scoreLineTrace(
      [for (final p in line()) MotorPoint(p.x, p.y + 40, p.elapsedMs)],
      ax: 38.4,
      ay: 160,
      bx: 281.6,
      by: 160,
    );
    expect(tracePasses(offGuide, circle: false), isFalse);
  });

  test('One Euro filter reduces slow tremor', () {
    final f = OneEuroFilter();
    final raw = [for (var i = 0; i < 200; i++) 100 + 4 * math.sin(i * 2.6)];
    final out = [for (var i = 0; i < raw.length; i++) f.filter(raw[i], i * 16)];
    double spread(List<double> v) =>
        v.skip(50).reduce(math.max) - v.skip(50).reduce(math.min);
    expect(spread(out), lessThan(spread(raw) / 2));
  });

  test('passing practice goes straight to drawing without flags', () {
    final clock = FakeCdtClock();
    final c = CdtDrawingController(
      attemptId: 'a1',
      clock: clock,
      motorCheck: true,
    );
    expect(c.stage, CdtStage.practiceCircle);
    expect(c.canSubmit, isFalse);
    trace(c, clock, circle());
    c.confirmPractice();
    expect(c.stage, CdtStage.practiceLine);
    trace(c, clock, line());
    c.confirmPractice();
    expect(c.stage, CdtStage.drawing);
    expect(c.motorOutcome!.status, MotorCheckStatus.passed);
    expect(c.smoothing, isFalse);
    c.pointer(event: CdtPointerEvent.down, pointerId: 2, x: 50, y: 50);
    c.pointer(event: CdtPointerEvent.up, pointerId: 2, x: 60, y: 60);
    final snap = c.snapshot();
    expect(snap.qualityFlags, isNot(contains('motor_check_failed')));
    expect(
      (snap.metadata['motor_check'] as Map)['status'],
      MotorCheckStatus.passed.name,
    );
  });

  test('two hard practices turn on smoothing then hold the score (판정 보류)', () {
    final clock = FakeCdtClock();
    final c = CdtDrawingController(
      attemptId: 'a1',
      clock: clock,
      motorCheck: true,
    );
    trace(c, clock, circle(tremor: 14));
    c.confirmPractice();
    trace(c, clock, line(tremor: 14));
    c.confirmPractice();
    expect(c.stage, CdtStage.practiceRetry);
    expect(c.smoothing, isTrue);
    c.retryPractice();
    // 보정을 켜도 안내선에서 크게 벗어나면 다시 실패한다.
    trace(c, clock, circle(r: 40));
    c.confirmPractice();
    trace(c, clock, [
      for (final p in line()) MotorPoint(p.x, p.y + 60, p.elapsedMs),
    ]);
    c.confirmPractice();
    expect(c.stage, CdtStage.drawing);
    final motor = c.motorOutcome!;
    expect(motor.status, MotorCheckStatus.failed);
    expect(motor.hold, isTrue);
    expect(motor.attempts, 2);
    c.pointer(event: CdtPointerEvent.down, pointerId: 2, x: 50, y: 50);
    c.pointer(event: CdtPointerEvent.up, pointerId: 2, x: 60, y: 60);
    expect(
      c.snapshot().qualityFlags,
      containsAll(['smoothing_applied', 'motor_check_failed']),
    );
  });

  test('a carried-over outcome starts in drawing; skipping is flagged', () {
    final clock = FakeCdtClock();
    final skipped = CdtDrawingController(
      attemptId: 'a1',
      clock: clock,
      motorCheck: true,
    )..skipPractice();
    expect(skipped.stage, CdtStage.drawing);
    expect(skipped.motorOutcome!.qualityFlags, ['motor_check_skipped']);
    final next = CdtDrawingController(
      attemptId: 'a2',
      clock: clock,
      motor: const MotorOutcome(
        status: MotorCheckStatus.passedWithSmoothing,
        attempts: 2,
      ),
    );
    expect(next.stage, CdtStage.drawing);
    expect(next.smoothing, isTrue);
  });

  testWidgets('practice screen shows guide, retry card and the 11:10 task', (
    tester,
  ) async {
    final clock = FakeCdtClock();
    final c = CdtDrawingController(
      attemptId: 'a1',
      clock: clock,
      motorCheck: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SizedBox(
            height: 700,
            child: CdtInputView(
              drawing: c,
              exporting: false,
              exportFailed: false,
              onSubmit: () {},
              onRestart: () {},
            ),
          ),
        ),
      ),
    );
    expect(findText('손가락 연습 1 / 2'), findsOneWidget);
    expect(find.byKey(const Key('cdt_practice_canvas')), findsOneWidget);
    trace(c, clock, circle(tremor: 14));
    c.confirmPractice();
    trace(c, clock, line(tremor: 14));
    c.confirmPractice();
    await tester.pump();
    expect(findText('한 번 더 해 볼까요?'), findsOneWidget);
    await tester.tap(findText('연습 건너뛰기'));
    await tester.pump();
    expect(find.byKey(const Key('cdt_canvas')), findsOneWidget);
    expect(findText(const CdtProtocol().instruction), findsOneWidget);
    expect(const CdtProtocol().instruction, contains('11시 10분'));
  });
}
