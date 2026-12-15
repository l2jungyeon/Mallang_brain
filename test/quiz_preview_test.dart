import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_controller.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_screen.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_visuals.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

import 'training_test_support.dart';

import 'package:mallang_brain/features/programs/training_catalog.dart';

import 'text_finder.dart';

class FakePreviewClock implements MonotonicClock {
  int now = 0;
  @override
  int get elapsedMs => now;
}

QuizPreviewSpec spec(PreviewKind kind) =>
    const QuizPreviewRepository().load().firstWhere((s) => s.kind == kind);
QuizPreviewController create(PreviewKind kind, FakePreviewClock clock) =>
    QuizPreviewController(spec(kind), clock: clock, random: Random(7));
void advance(QuizPreviewController c, FakePreviewClock clock, int ms) {
  c.acknowledgeFrame(c.revision);
  clock.now += ms;
  c.tick();
}

void toResponse(QuizPreviewController c, FakePreviewClock clock) {
  for (var i = 0; c.stage != PreviewStage.response && i < 100; i++) {
    if (c.stage == PreviewStage.learning && c.trial.manualLearning) {
      c.acknowledgeFrame(c.revision);
      c.completeStudy();
    } else if (c.spec.kind == PreviewKind.matrixRotation &&
        c.stage == PreviewStage.learning) {
      c.acknowledgeFrame(c.revision);
      c.completePatternLearning();
    } else {
      advance(c, clock, 5000);
    }
  }
  expect(c.stage, PreviewStage.response);
  c.acknowledgeFrame(c.revision);
}

// Search the finite task state graph, verifying each generated goal is reachable.
List<(int, int)> solveTower(List<List<int>> start, List<List<int>> goal) {
  final queue = Queue<(List<List<int>>, List<(int, int)>)>()..add((start, []));
  final seen = <String>{};
  while (queue.isNotEmpty) {
    final (state, path) = queue.removeFirst();
    final key = jsonEncode(state);
    if (!seen.add(key)) continue;
    if (key == jsonEncode(goal)) return path;
    for (var from = 0; from < 3; from++) {
      if (state[from].isEmpty) continue;
      for (var to = 0; to < 3; to++) {
        if (from == to || state[to].length >= towerCapacities[to]) continue;
        final next = [
          for (final peg in state) [...peg],
        ];
        next[to].add(next[from].removeLast());
        queue.add((next, [...path, (from, to)]));
      }
    }
  }
  throw StateError('Unreachable goal');
}

void main() {
  test('retained references resolve and all registered Korean activities are reachable', () {
    final data = jsonDecode(
      File('cognitive_health_data/references/domain_index.json')
          .readAsStringSync(),
    ) as Map;
    final paths = <String>{
      for (final d in data['domains'] as List)
        for (final r in d['resources'] as List) r['path'] as String,
    };
    final specs = const QuizPreviewRepository().load();
    expect(specs.map((s) => s.kind).toSet(), PreviewKind.values.toSet());
    for (final path in specs.expand((s) => s.sourcePaths).toSet()) {
      expect(
        FileSystemEntity.typeSync(path),
        isNot(FileSystemEntityType.notFound),
        reason: path,
      );
    }
    expect(
      paths.any(
        (p) =>
            p.startsWith('sources/analogy_questions') ||
            p.startsWith('sources/OpenTriviaQA'),
      ),
      false,
    );
    for (final e in TrainingCatalog.of(PreviewKind.recognition)) {
      final p = e['stimulus'];
      final study = p['learning'] as List;
      expect(study.toSet().length, study.length);
      expect(study, isNot(contains(p['lure'])));
    }
  });

  test('PCPT and Vigilance have different original go/no-go rules', () {
    final cpt = buildPreviewTrials(PreviewKind.continuousAttention, 0);
    expect(cpt.where((t) => !t.go).map((t) => t.text), ['X']);
    expect(cpt.where((t) => t.text != 'X').every((t) => t.go), isTrue);
    final vigil = buildPreviewTrials(PreviewKind.vigilance, 0);
    expect(vigil.where((t) => t.go).every((t) => t.text == 'X'), isTrue);
    expect(vigil.where((t) => !t.go).map((t) => t.text), ['K', 'Z']);
  });

  test('cue conditions and hearts/flowers side mapping include all cases', () {
    final spatial = buildPreviewTrials(PreviewKind.spatialCue, 0);
    expect(spatial.map((t) => (t.side, t.cueSide)).toSet(), {
      (0, 0),
      (1, 1),
      (0, 1),
      (1, 0),
      (0, 2),
      (1, 2),
    });
    final hearts = buildPreviewTrials(PreviewKind.heartsFlowers, 0);
    for (final t in hearts) {
      expect(t.answer, t.text == 'heart' ? t.side : 1 - t.side);
    }
    expect(hearts.map((t) => (t.text, t.side)).toSet().length, 4);
    expect(
      buildPreviewTrials(
        PreviewKind.flanker,
        0,
      ).where((t) => t.condition == '일치').length,
      2,
    );
    expect(
      buildPreviewTrials(
        PreviewKind.stroop,
        0,
      ).where((t) => t.condition.startsWith('일치')).length,
      2,
    );
    expect(
      buildPreviewTrials(PreviewKind.goNoGo, 0, peblGoNoGo: true)[4].condition,
      contains('역전'),
    );
  });

  test('mental reflection and sequential 5x5 matrix have actual negative conditions', () {
    expect(
      buildPreviewTrials(
        PreviewKind.mentalRotation,
        0,
      ).where((t) => t.mirror).length,
      2,
    );
    final matrices = buildPreviewTrials(PreviewKind.matrixRotation, 0);
    expect(matrices.every((t) => t.referenceCells.length == 5), isTrue);
    expect(matrices.first.cells, rotateMatrix(matrixReference));
    expect(matrices.last.cells, isNot(rotateMatrix(matrixReference)));
  });

  test('PEBL reversal requires a new rule acknowledgement', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.goNoGo, clock);
    addTearDown(c.dispose);
    c.setGoNoGoProtocol(true);
    c.start();
    for (var i = 0; i < 4; i++) {
      toResponse(c, clock);
      if (c.trial.go) {
        c.choose(c.trial.answer ?? 0);
      } else {
        advance(c, clock, c.protocol.responseMs);
      }
      c.next();
    }
    expect(c.index, 4);
    expect(c.stage, PreviewStage.ready);
    expect(c.observations.length, 4);
    c.choose(0);
    expect(c.observations.length, 4);
    c.start();
    toResponse(c, clock);
    expect(c.stage, PreviewStage.response);
  });

  test('PCPT hides letter but keeps its response window', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.continuousAttention, clock);
    addTearDown(c.dispose);
    c.start();
    toResponse(c, clock);
    advance(c, clock, 251);
    expect(c.targetHidden, isTrue);
    expect(c.stage, PreviewStage.response);
    c.choose(c.trial.answer ?? 0);
    expect(c.observations.single.correct, isTrue);
  });

  test('matrix learning is self paced and blocks early responses', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.matrixRotation, clock);
    addTearDown(c.dispose);
    c.start();
    advance(c, clock, 60000);
    expect(c.stage, PreviewStage.learning);
    c.choose(0);
    expect(c.observations, isEmpty);
    c.completePatternLearning();
    expect(c.stage, PreviewStage.delay);
    toResponse(c, clock);
    c.choose(c.trial.answer!);
    expect(c.observations.single.correct, isTrue);
  });

  for (final kind in PreviewKind.values) {
    test(
      '${kind.name} completes valid trials once, fresh session clears observations',
      () {
        final clock = FakePreviewClock();
        final c = create(kind, clock);
        addTearDown(c.dispose);
        c.start();
        c.start();
        final count = c.trials.length;
        while (c.stage != PreviewStage.completed) {
          toResponse(c, clock);
          if (completeAddedTraining(c)) {
            // Self-check, reconstruction, and tile rotation use their own inputs.
          } else if (kind == PreviewKind.corsi) {
            for (final p in c.expectedSequence) {
              c.tapPosition(p);
            }
          } else if (kind == PreviewKind.tower) {
            final path = solveTower(c.pegs, c.trial.goal);
            expect(path, isNotEmpty);
            for (final move in path) {
              c.tapPeg(move.$1);
              c.tapPeg(move.$2);
            }
          } else if (kind == PreviewKind.freeRecall) {
            c.recall(c.trial.learning.join(' '));
          } else if (kind == PreviewKind.pairedRecall) {
            c.recall(c.trial.answerText!);
          } else if (!c.trial.go) {
            advance(c, clock, c.protocol.responseMs);
          } else {
            clock.now += 100;
            c.choose(c.trial.answer!);
          }
          expect(c.stage, PreviewStage.feedback);
          final recorded = c.observations.length;
          c.choose(0);
          c.recall('late');
          c.tick();
          expect(c.observations.length, recorded);
          c.next();
        }
        expect(c.observations.length, count);
        expect(c.observations.every((r) => r.correct != false), isTrue);
        c.reset(next: true);
        expect(c.stage, PreviewStage.ready);
        expect(c.observations, isEmpty);
      },
    );
  }

  test('frame acknowledgments gate timing and stale/reset callbacks cannot restart', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.simpleReaction, clock);
    c.start();
    final old = c.revision;
    clock.now = 99999;
    c.tick();
    expect(c.stage, PreviewStage.fixation);
    c.acknowledgeFrame(old);
    // 단순 반응: 원이 나오기 전에 누르면 틀린 것으로 끝난다(2026-11-30).
    c.choose(0);
    expect(c.earlyResponses, 1);
    expect(c.observations.single.correct, isFalse);
    expect(c.observations.single.responseMs, isNull);
    expect(c.stage, PreviewStage.feedback);
    c.next();
    toResponse(c, clock);
    clock.now += 123;
    c.choose(0);
    expect(c.observations.last.responseMs, 123);
    expect(c.observations.last.correct, isTrue);
    c.reset();
    c.acknowledgeFrame(old);
    clock.now += 50000;
    c.tick();
    expect(c.stage, PreviewStage.ready);
    c.dispose();
    c.tick();
    c.acknowledgeFrame(old);
  });

  test('late response is omission, non-target press is commission, no-response has no RT', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.vigilance, clock);
    addTearDown(c.dispose);
    c.start();
    toResponse(c, clock);
    clock.now += c.protocol.responseMs + 1;
    c.choose(0);
    expect(c.observations.single.omission, isTrue);
    expect(c.observations.single.responseMs, isNull);
    c.next();
    toResponse(c, clock);
    c.choose(0);
    expect(c.observations.last.commission, isTrue);
    c.next();
    toResponse(c, clock);
    c.choose(0);
    c.next();
    toResponse(c, clock);
    advance(c, clock, c.protocol.responseMs);
    expect(c.observations.last.correct, isTrue);
    expect(c.observations.last.responseMs, isNull);
  });

  test('tower capacity violations do not move balls and goal detection is automatic', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.tower, clock);
    addTearDown(c.dispose);
    c.start();
    c.acknowledgeFrame(c.revision);
    c.tapPeg(1);
    c.tapPeg(0);
    c.tapPeg(0);
    c.tapPeg(2);
    c.tapPeg(0);
    c.tapPeg(2);
    expect(c.illegalMoves, 1);
    expect(c.moves, 2);
    expect(c.pegs.expand((p) => p).toSet(), {0, 1, 2});
    c.reset();
    c.start();
    c.acknowledgeFrame(c.revision);
    c.tapPeg(0);
    c.tapPeg(1);
    expect(c.stage, PreviewStage.feedback);
    expect(c.observations.single.moves, 1);
  });

  test('free recall counts unique matches, intrusion and duplicate without raw text', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.freeRecall, clock);
    addTearDown(c.dispose);
    c.start();
    c.recall('사과');
    expect(c.observations, isEmpty);
    toResponse(c, clock);
    c.recall('사과 사과 기차 목록밖');
    final result = c.observations.single;
    expect(result.recalled, 2);
    expect(result.intrusions, 1);
    expect(result.duplicates, 1);
  });

  test(
    'DRM lure is unseen, false recognition captured separately from old hits',
    () {
      final clock = FakePreviewClock();
      final c = create(PreviewKind.recognition, clock);
      addTearDown(c.dispose);
      c.start();
      toResponse(c, clock);
      c.choose(0);
      c.next();
      toResponse(c, clock);
      expect(c.trial.learning, isNot(contains(c.trial.text)));
      c.choose(1 - c.trial.answer!);
      expect(c.observations.last.correct, isFalse);
      expect(c.observations.last.lureFalseAlarm, isTrue);
    },
  );

  test('interrupt prevents late ticks and inputs from completing a trial', () {
    final clock = FakePreviewClock();
    final c = create(PreviewKind.spatialCue, clock);
    addTearDown(c.dispose);
    c.start();
    toResponse(c, clock);
    c.interrupt();
    clock.now += 50000;
    c.choose(0);
    c.tick();
    expect(c.stage, PreviewStage.interrupted);
    expect(c.observations.single.status, PreviewResponseStatus.interrupted);
    expect(c.observations.single.correct, isNull);
  });

  for (final fixture in const QuizPreviewRepository().load()) {
    testWidgets(
      '${fixture.kind.name}: automatic stages render at 320px with large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final clock = FakePreviewClock();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: QuizPreviewScreen(
              spec: fixture,
              clock: clock,
              random: Random(4),
            ),
          ),
        );
        await tester.ensureVisible(findText('테스트 시작'));
        await tester.tap(findText('테스트 시작'));
        await tester.pump();
        for (
          var i = 0;
          i < 80 &&
              find
                  .byKey(const ValueKey('preview_phase_response'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          if (fixture.kind == PreviewKind.matrixRotation &&
              findText('패턴 기억 완료').evaluate().isNotEmpty) {
            await tester.ensureVisible(findText('패턴 기억 완료'));
            await tester.tap(findText('패턴 기억 완료'));
            await tester.pump();
          }
          if (findText('읽었어요 · 이야기 가리기').evaluate().isNotEmpty) {
            await tester.ensureVisible(findText('읽었어요 · 이야기 가리기'));
            await tester.tap(findText('읽었어요 · 이야기 가리기'));
            await tester.pump();
          }
          clock.now += 5000;
          await tester.pump(const Duration(milliseconds: 25));
          expect(tester.takeException(), isNull);
        }
        expect(
          find.byKey(const ValueKey('preview_phase_response')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        if (fixture.kind == PreviewKind.tower) {
          expect(findText('목표 배치'), findsOneWidget);
          expect(find.byType(PreviewTower), findsNWidgets(2));
        }
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        // 일시정지 중에는 프레임이 꺼져 화면을 다시 그리지 않는다. 다시 켜진 뒤 중단 안내를 확인한다.
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
        expect(findTextContaining('테스트 중단'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'home opens 20-type gallery and choice result displays actual feedback',
    (tester) async {
      await tester.pumpWidget(const MallangApp());
      final entry = findText('퀴즈 GUI 미리보기 (개발용)');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(
        findText('전체 ${PreviewKind.values.length}유형 연속 테스트'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        findText('관계 유추'),
        300,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(findText('관계 유추'));
      await tester.pumpAndSettle();
      await tester.tap(findText('관계 유추'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(findText('테스트 시작'));
      await tester.tap(findText('테스트 시작'));
      await tester.pump();
      await tester.ensureVisible(findText('자르기'));
      await tester.tap(findText('자르기'));
      await tester.pump();
      expect(findText('정답 / 규칙 충족'), findsOneWidget);
      expect(findText('정답: 자르기'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
