import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/programs/adaptive_program.dart';
import 'package:mallang_brain/features/programs/adaptive_session.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_controller.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_screen.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/programs/training_catalog.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';

import 'text_finder.dart';

class TrainingClock implements MonotonicClock {
  int now = 0;
  @override
  int get elapsedMs => now;
}

QuizPreviewSpec trainingSpec(PreviewKind k) =>
    const QuizPreviewRepository().load().firstWhere((s) => s.kind == k);

void main() {
  test('bundled catalog equals compiler input, preserves units, sources and all seven domains', () {
    final disk = jsonDecode(
      File('cognitive_health_data/bundled/catalog.json').readAsStringSync(),
    ) as List;
    expect(TrainingCatalog.entries, disk);
    expect(disk.length, 300);
    expect(disk.map((e) => e['id']).toSet().length, 300);
    expect(disk.where((e) => e['unit_type'] == 'fixed_item').length, 132);
    expect(disk.where((e) => e['unit_type'] == 'learning_episode').length, 72);
    expect(disk.where((e) => e['unit_type'] == 'generator_qa_case').length, 96);
    expect(disk.map((e) => e['domains']['primary']).toSet(), domainIds.toSet());
    for (final e in disk) {
      expect(e['usage_scope'], 'training_only');
      expect(e['license']['spdx'], isNotEmpty);
      expect(e['attribution'], isNotEmpty);
      expect(e['app_estimates']['difficulty'], isNull);
      expect(e['review_status']['older_adult_pilot'], 'not_started');
      final p = e['stimulus'];
      if (p['choices'] != null) {
        expect(
          (p['choices'] as List).toSet().length,
          (p['choices'] as List).length,
        );
        expect(
          p['answer'],
          inInclusiveRange(0, (p['choices'] as List).length - 1),
        );
      }
      if (p['image_asset'] != null) {
        expect(File(p['image_asset'] as String).existsSync(), true);
      }
    }
    final concept = (jsonDecode(
      File('cognitive_health_data/bundled/concepts.json').readAsStringSync(),
    ) as List).first;
    expect(
      concept['source_measurements'].first['raw_column'],
      'Number of Responses',
    );
    expect(concept['source_measurements'].first['value'], 78);
    expect(concept['source_measurements'].first['age_group'], 'unconfirmed');
  });

  test('picture naming self-check never becomes correct/incorrect adaptive evidence', () {
    final clock = TrainingClock();
    final trial = TrainingCatalog.create(PreviewKind.pictureNaming, 0, 0)!;
    final c = QuizPreviewController(
      trainingSpec(PreviewKind.pictureNaming),
      clock: clock,
      suppliedTrials: [trial],
    );
    addTearDown(c.dispose);
    c.start();
    c.acknowledgeFrame(c.revision);
    clock.now = 60000;
    c.tick();
    expect(c.stage, PreviewStage.response);
    c.revealName();
    c.revealName();
    final observation = c.observations.single;
    expect(observation.correct, isNull);
    expect(observation.selfChecked, true);
    final history = MemoryProgramHistoryRepository();
    final activity = programActivities.firstWhere(
      (a) => a.kind == PreviewKind.pictureNaming,
    );
    DifficultyController(history).accept(
      activity,
      PracticeRecord(
        id: 'self',
        sessionId: 's',
        blockId: 'b',
        kind: activity.kind,
        observation: observation,
      ),
    );
    expect(history.level(activity.kind), 0);
  });

  test('story study waits without a deadline, hides before response and records actual interval', () {
    final clock = TrainingClock();
    final c = QuizPreviewController(
      trainingSpec(PreviewKind.storyRecall),
      clock: clock,
      suppliedTrials: [TrainingCatalog.create(PreviewKind.storyRecall, 0, 0)!],
      protocol: const PreviewProtocol(
        limitGeneralResponses: false,
        delayMs: 1500,
      ),
    );
    addTearDown(c.dispose);
    c.start();
    c.acknowledgeFrame(c.revision);
    clock.now = 120000;
    c.tick();
    expect(c.stage, PreviewStage.learning);
    final old = c.revision;
    c.completeStudy(expectedRevision: old);
    c.acknowledgeFrame(c.revision);
    clock.now += 1600;
    c.tick();
    c.acknowledgeFrame(c.revision);
    expect(c.stage, PreviewStage.response);
    c.completeStudy(expectedRevision: old);
    clock.now += 60000;
    c.tick();
    expect(c.stage, PreviewStage.response);
    c.choose(c.trial.answer!);
    expect(c.observations.single.correct, true);
    expect(c.observations.single.retentionIntervalMs, 1600);
  });

  test(
    'grid copy validates actual selected cells and ignores stale callbacks',
    () {
      final c = QuizPreviewController(
        trainingSpec(PreviewKind.gridCopy),
        suppliedTrials: [TrainingCatalog.create(PreviewKind.gridCopy, 1, 30)!],
      );
      addTearDown(c.dispose);
      c.start();
      c.acknowledgeFrame(c.revision);
      final old = c.revision;
      c.tapGrid(c.trial.referenceCells.first);
      c.submitGrid();
      expect(c.observations.single.correct, false);
      c.reset();
      c.start();
      c.acknowledgeFrame(c.revision);
      c.tapGrid(0, expectedRevision: old);
      expect(c.selectedCells, isEmpty);
      for (final i in c.trial.referenceCells) {
        c.tapGrid(i);
      }
      c.submitGrid();
      c.submitGrid();
      expect(c.observations.single.correct, true);
    },
  );

  test('Net solutions satisfy boundaries, reciprocity, connectivity and absence of loops', () {
    for (final entry in TrainingCatalog.of(PreviewKind.netPuzzle)) {
      final p = entry['stimulus'];
      final solution = List<int>.from(p['solution'] as List);
      final size = p['matrix_size'] as int;
      expect(validNet(solution, size), true);
      final broken = [...solution]..[0] = 15;
      expect(validNet(broken, size), false);
    }
    // A reciprocal closed 2x2 ring has no boundary leak but is not a tree.
    expect(validNet([6, 12, 3, 9], 2), false);
  });

  test('recognition retains its study set across block probes and excludes unseen lures', () {
    final activity = programActivities.firstWhere(
      (a) => a.kind == PreviewKind.recognition,
    );
    final session = AdaptiveProgramSession(
      AdaptiveProgramPlan([ProgramBlock('r', activity)], {}, 100),
      MemoryProgramHistoryRepository(),
    );
    addTearDown(session.dispose);
    final study = session.trials.first.learning;
    for (var i = 1; i < activity.trials; i++) {
      final trial = session.makeTrial(i);
      expect(trial.learning, study);
      expect(trial.recallOnly, true);
      final expectedOld = trial.choices[trial.answer!] == '보았어요';
      expect(study.contains(trial.text), expectedOld);
    }
  });

  test('reviewed Korean aliases count once and do not retain typed text', () {
    final c = QuizPreviewController(
      trainingSpec(PreviewKind.freeRecall),
      suppliedTrials: const [
        PreviewTrial(condition: 'alias', learning: ['젖소'], recallOnly: true),
      ],
    );
    addTearDown(c.dispose);
    c.start();
    c.acknowledgeFrame(c.revision);
    c.recall('소 젖소');
    expect(c.observations.single.recalled, 1);
    expect(c.observations.single.duplicates, 1);
    expect(c.observations.single.intrusions, 0);
  });

  testWidgets(
    'picture is real bundled PNG; the spoken name is typed and scored',
    (tester) async {
      final t = TrainingCatalog.create(PreviewKind.pictureNaming, 0, 0)!;
      await tester.pumpWidget(
        MaterialApp(
          home: QuizPreviewScreen(
            spec: trainingSpec(PreviewKind.pictureNaming),
            suppliedTrials: [t],
            training: true,
          ),
        ),
      );
      await tester.tap(findText('활동 시작'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(findText('정답: ${t.answerText}'), findsNothing);
      // 아무것도 적지 않았으면 확인 버튼이 꺼져 있다(2026-11-30 사용자 요청).
      FilledButton confirm() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('name_confirm')),
      );
      expect(confirm().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(confirm().onPressed, isNull);
      // 소리 내어 말한 이름을 적으면 채점(2026-11-30): '…예요'처럼 덧붙여도 맞음.
      await tester.enterText(find.byType(TextField), '${t.answerText}예요');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);
      await tester.tap(findText('확인'));
      await tester.pumpAndSettle();
      expect(findText('맞았어요!'), findsOneWidget);
      // 정답은 말랑이 결과 상자 안에만(밖의 '정답 단어:' 줄 없음).
      expect(findText('정답: ${t.answerText}'), findsOneWidget);
      expect(findTextContaining('정답 단어'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
