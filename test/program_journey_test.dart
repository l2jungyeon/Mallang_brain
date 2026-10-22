import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/programs/program_content.dart';
import 'package:mallang_brain/features/programs/program_journey.dart';
import 'package:mallang_brain/features/programs/program_journey_screen.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

class _Clock implements MonotonicClock {
  int now = 0;
  @override
  int get elapsedMs => now;
}

List<ProgramSummary> catalogue() =>
    (jsonDecode(File('assets/mock/programs.json').readAsStringSync()) as List)
        .map((p) => ProgramSummary.fromJson(p as Map<String, dynamic>))
        .toList();

class _Repository implements ProgramRepository {
  bool fail = false;
  int loads = 0;
  @override
  Future<List<ProgramSummary>> load() async {
    loads++;
    if (fail) throw StateError('Network failure');
    return catalogue();
  }

  @override
  Future<ProgramSummary> getById(String id) async =>
      catalogue().firstWhere((p) => p.id == id);
}

void main() {
  test('composer covers all seven domains, prioritizes approved recommendations, keeps result intact', () {
    final result = ScreeningResult.fromJson(
      jsonDecode(
        File('assets/mock/screening_completed.json').readAsStringSync(),
      ) as Map<String, dynamic>,
    );
    final adapted = ScreeningResult(
      analysisId: result.analysisId,
      status: result.status,
      tasks: result.tasks,
      domains: result.domains,
      guidelineStatus: result.guidelineStatus,
      guideline: result.guideline,
      recommendations: const [
        ProgramRecommendation('demo_category_01', [
          'language',
          'semantic_memory',
        ], 'demo'),
      ],
    );
    final plan = ProgramJourneyPlan.compose(catalogue(), adapted);
    expect(plan.items.length, 13);
    expect(plan.items.first.domain, 'language');
    expect(plan.items.map((i) => i.domain).toSet(), domainIds.toSet());
    expect(plan.items.map((i) => i.id).toSet().length, 13);
    expect(
      adapted.domains.firstWhere((d) => d.id == 'episodic_memory').status,
      DomainStatus.notEvaluated,
    );
    expect(() => ProgramJourneyPlan.compose([], adapted), throwsArgumentError);
  });

  test('rotation answers match a clockwise transformation', () {
    for (final item in activityItems.where((i) => i.grid)) {
      final input = item.stimulus
          .split('\n')
          .map((row) => row.split(' '))
          .toList();
      final rotated = List.generate(
        2,
        (r) => List.generate(2, (c) => input[1 - c][r]).join(' '),
      ).join('\n');
      expect(item.choices[item.answer], rotated);
    }
  });

  test('one journey guards duplicate/stale answers and next, records timing, resets new attempts', () {
    final clock = _Clock();
    final c = ProgramJourneyController(
      ProgramJourneyPlan(activityItems.take(2).toList()),
      clock: clock,
    );
    addTearDown(c.dispose);
    c.start();
    final firstAttempt = c.attemptId;
    clock.now = 42;
    c.choose(c.current.id, c.current.answer);
    c.choose(c.current.id, 1);
    expect(c.responses.single.elapsedMs, 42);
    expect(c.responses.single.correct, isTrue);
    c.next('rotation_1');
    c.next('rotation_1');
    c.choose('rotation_1', 0);
    expect(c.index, 1);
    expect(c.responses.length, 1);
    c.choose(c.current.id, c.current.answer);
    c.next(c.current.id);
    expect(c.stage, JourneyStage.completed);
    expect(c.progress, 1);
    c.start();
    expect(c.attemptId, isNot(firstAttempt));
    expect(c.responses, isEmpty);
    c.interrupt();
    c.choose(c.current.id, 0);
    expect(c.stage, JourneyStage.interrupted);
    expect(c.responses, isEmpty);
  });

  test('memory requires learning; unique exact words count once without raw text storage', () {
    final c = ProgramJourneyController(
      ProgramJourneyPlan([
        activityItems.firstWhere((i) => i.kind == ActivityKind.memory),
      ]),
    );
    addTearDown(c.dispose);
    c.start();
    final id = c.current.id;
    c.recall(id, '사과');
    expect(c.responses, isEmpty);
    c.beginRecall(id);
    c.recall(id, '사과, 사과 기차\n목록밖');
    expect(c.responses.single.recalledCount, 2);
    expect(c.responses.single.correct, isNull);
  });

  test('reaction early taps, delayed ticks, monotonic response, timeout recorded once', () {
    final clock = _Clock();
    final c = ProgramJourneyController(
      ProgramJourneyPlan(
        activityItems.where((i) => i.kind == ActivityKind.reaction).toList(),
      ),
      clock: clock,
    );
    addTearDown(c.dispose);
    c.start();
    var id = c.current.id;
    c.startReaction(id);
    c.react(id);
    expect(c.responses, isEmpty);
    expect(c.earlyTaps, 1);
    c.startReaction(id);
    clock.now = 5000;
    c.tick();
    clock.now = 5123;
    c.react(id);
    expect(c.responses.single.reactionMs, 123);
    expect(c.responses.single.earlyTaps, 1);
    c.next(id);
    id = c.current.id;
    c.startReaction(id);
    clock.now += 1500;
    c.tick();
    clock.now += 10001;
    c.tick();
    c.react(id);
    expect(c.responses.length, 2);
    expect(c.responses.last.timedOut, isTrue);
  });

  testWidgets(
    'start once flows through all activities to completion, no domain selection, supports restart',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _Repository();
      final clock = _Clock();
      await tester.pumpWidget(
        MaterialApp(
          home: ProgramJourneyScreen(repository: repository, clock: clock),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('인지 프로그램 목록'), findsNothing);
      await _tap(tester, '시작!');
      for (final item in activityItems) {
        expect(find.text(item.prompt), findsOneWidget);
        if (item.kind == ActivityKind.choice) {
          await _tap(tester, item.choices[item.answer]);
        } else if (item.kind == ActivityKind.memory) {
          await _tap(tester, '단어 가리기');
          expect(find.text(activityMemoryWords.join(' · ')), findsNothing);
          await tester.enterText(find.byType(TextField), '사과 기차');
          await _tap(tester, '회상 완료');
        } else {
          await _tap(tester, '준비 시작');
          clock.now += 1600;
          await tester.pump(const Duration(milliseconds: 60));
          clock.now += 150;
          await _tap(tester, '반응');
        }
        await _tap(tester, item == activityItems.last ? '활동 마치기' : '다음 활동');
      }
      expect(find.text('오늘 활동 완료'), findsOneWidget);
      expect(repository.loads, 1);
      await _tap(tester, '새 회차 시작');
      expect(find.text('활동 1 / 13'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('처음부터 다시'), findsOneWidget);
      expect(find.text('오늘 활동 완료'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'catalogue failure stays error and retries; back can keep or interrupt activity',
    (tester) async {
      final repository = _Repository()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ProgramJourneyScreen(repository: repository),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await _tap(tester, '열기');
      expect(find.text('시작!'), findsNothing);
      repository.fail = false;
      await _tap(tester, '다시 불러오기');
      await _tap(tester, '시작!');
      await tester.tap(find.byTooltip('활동 나가기'));
      await tester.pumpAndSettle();
      await _tap(tester, '계속 활동');
      expect(find.text('활동 1 / 13'), findsOneWidget);
      await tester.tap(find.byTooltip('활동 나가기'));
      await tester.pumpAndSettle();
      await _tap(tester, '활동 중단');
      expect(find.text('열기'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}
