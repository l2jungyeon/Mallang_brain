import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';
import 'package:mallang_brain/features/screening/domain/motor_check.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_drawing_controller.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_input_view.dart';

import 'screen_walk_support.dart' show loadAppFonts;
import 'text_finder.dart';

/// 검사 화면(app.dart)과 같은 틀: 제목·진행 표시 / 그림판 / 건너뛰기·중단.
Widget _screen(CdtDrawingController drawing) => MaterialApp(
  theme: buildAppTheme(),
  home: FitPage(
    title: '시계 그리기',
    leading: const BackButton(),
    header: const StepProgress(position: 2, total: 6),
    body: CdtInputView(
      drawing: drawing,
      exporting: false,
      exportFailed: false,
      onSubmit: () {},
      onRestart: () {},
    ),
    bottom: Row(
      children: [
        Expanded(
          flex: 3,
          child: TextButton(onPressed: () {}, child: const Text('이 검사 건너뛰기')),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: OutlinedButton(onPressed: () {}, child: const Text('검사 중단')),
        ),
      ],
    ),
  ),
);

void main() {
  // 실제 글꼴로: 시험 글꼴은 글자가 넓어 지시문이 세 줄이 되어 그림판이 작아진다.
  setUpAll(loadAppFonts);
  practiceDemoTests();

  // 2026-11-30 사용자 보고: 휴대폰 브라우저(세로가 짧음)에서 그림판이 290dp 에 그쳤다.
  for (final size in [const Size(360, 640), const Size(390, 664)]) {
    testWidgets('phone browser $size: clock canvas spans the screen width', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final drawing = CdtDrawingController(
        attemptId: 'browser_attempt',
        motor: const MotorOutcome(status: MotorCheckStatus.passed, attempts: 1),
      );
      addTearDown(drawing.dispose);
      await tester.pumpWidget(_serverFrame(drawing));
      await tester.pumpAndSettle();
      final canvas = tester.getRect(find.byKey(const Key('cdt_canvas')));
      expect(canvas.width, moreOrLessEquals(size.width - 8, epsilon: 0.5));
      expect(canvas.height, moreOrLessEquals(canvas.width, epsilon: 0.5));
      expect(tester.takeException(), isNull);
    });
  }

  // 2026-11-25 실기기(360×780dp): 그림판이 236dp 로 화면 폭(본문 320dp)보다 좁았다.
  testWidgets('clock canvas is a square as wide as the page content', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.padding = const FakeViewPadding(top: 90, bottom: 144);
    addTearDown(tester.view.reset);
    final drawing = CdtDrawingController(
      attemptId: 'layout_attempt',
      motor: const MotorOutcome(
        status: MotorCheckStatus.passedWithSmoothing,
        attempts: 2,
      ),
    );
    addTearDown(drawing.dispose);
    await tester.pumpWidget(_screen(drawing));
    await tester.pumpAndSettle();

    final canvas = find.byKey(const Key('cdt_canvas'));
    final before = tester.getRect(canvas);
    final prompt = tester.getRect(find.byType(PromptBox));
    expect(before.width, moreOrLessEquals(360 - 2 * 20, epsilon: 0.5));
    expect(before.height, moreOrLessEquals(before.width, epsilon: 0.5));
    expect(prompt.width, moreOrLessEquals(before.width, epsilon: 0.5));
    expect(prompt.bottom, lessThanOrEqualTo(before.top));
    // 떨림 보정 표시는 지시문 상자가 아니라 그림판 아래 한 줄에 있다.
    expect(findText('떨림 보정 켜짐 · 크게 그려 주세요.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PromptBox),
        matching: find.byType(ToneChip),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    // 그리는 도중·뒤에 아래 문구가 바뀌어도 그림판과 지시문은 그대로다.
    final gesture = await tester.startGesture(before.center);
    await gesture.moveBy(const Offset(30, 20));
    await tester.pump();
    expect(findText('손가락을 떼면 제출할 수 있어요.'), findsOneWidget);
    expect(tester.getRect(canvas), before);
    expect(tester.getRect(find.byType(PromptBox)), prompt);
    await gesture.up();
    await tester.pump();
    expect(drawing.strokes.single.status, CdtStrokeStatus.completed);
    expect(findText('다 그렸으면 그림 제출을 눌러 주세요.'), findsOneWidget);
    expect(tester.getRect(canvas), before);
    expect(tester.getRect(find.byType(PromptBox)), prompt);
  });

  testWidgets('large text keeps the canvas square and on screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.padding = const FakeViewPadding(top: 90, bottom: 144);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final drawing = CdtDrawingController(
      attemptId: 'layout_attempt_large',
      motor: const MotorOutcome(status: MotorCheckStatus.failed, attempts: 2),
    );
    addTearDown(drawing.dispose);
    await tester.pumpWidget(_screen(drawing));
    await tester.pumpAndSettle();

    final canvas = tester.getRect(find.byKey(const Key('cdt_canvas')));
    final prompt = tester.getRect(find.byType(PromptBox));
    expect(canvas.height, moreOrLessEquals(canvas.width, epsilon: 0.5));
    expect(canvas.width, greaterThan(200));
    expect(prompt.bottom, lessThanOrEqualTo(canvas.top));
    expect(
      tester.getRect(find.widgetWithText(FilledButton, '그림 제출')).top,
      greaterThan(canvas.bottom),
    );
    expect(findText('판정 보류 · 점수는 매기지 않아요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// 검사 화면(서버 모드: 데모 줄 없음)의 시계 틀: 위 얇은 단계 표시, 아래 줄 없음,
/// 그림판은 화면 가장자리 4dp 까지(2026-11-30).
Widget _serverFrame(CdtDrawingController drawing) => MaterialApp(
  theme: buildAppTheme(),
  home: FitPage(
    title: '시계 그리기',
    leading: const BackButton(),
    bleed: 16,
    actions: [TextButton(onPressed: () {}, child: const Text('이 검사 건너뛰기'))],
    header: const StepProgress(position: 2, total: 6, compact: true),
    body: CdtInputView(
      drawing: drawing,
      exporting: false,
      exportFailed: false,
      onSubmit: () {},
      onRestart: () {},
      bleed: 16,
    ),
  ),
);

/// 손가락 연습 시범(2026-11-30): 그리기 전 손가락이 점선을 따라 그리고, 손대면
/// 사라지며, 세 번 보여 준 뒤 멈춘다.
void practiceDemoTests() {
  const finger = ValueKey('practice_demo_finger');
  Future<CdtDrawingController> practice(WidgetTester tester) async {
    final drawing = CdtDrawingController(
      attemptId: 'demo_attempt',
      motorCheck: true,
    );
    addTearDown(drawing.dispose);
    await tester.pumpWidget(_screen(drawing));
    await tester.pump(const Duration(milliseconds: 800));
    return drawing;
  }

  testWidgets('finger demo plays before input and hides once drawing starts', (
    tester,
  ) async {
    await practice(tester);
    expect(find.byKey(finger), findsOneWidget);
    final canvas = tester.getRect(find.byKey(const Key('cdt_practice_canvas')));
    final gesture = await tester.startGesture(canvas.center);
    await gesture.moveBy(const Offset(40, 10));
    await tester.pump();
    expect(find.byKey(finger), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('finger demo stops after three runs', (tester) async {
    await practice(tester);
    await tester.pump(const Duration(seconds: 12));
    expect(find.byKey(finger), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
