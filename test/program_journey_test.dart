import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/programs/program_content.dart';
import 'package:mallang_brain/features/programs/program_journey.dart';
import 'package:mallang_brain/features/programs/program_journey_screen.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/programs/adaptive_content.dart';
import 'package:mallang_brain/features/programs/adaptive_program.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

import 'text_finder.dart';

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

class _OneType implements ProgramContentRepository {
  @override
  List<ProgramActivity> get supported => [
    programActivities.firstWhere((a) => a.kind == PreviewKind.analogy),
  ];
  @override
  PreviewTrial create(
    ProgramActivity activity,
    int level,
    int seed, {
    bool practice = false,
    ProgramBlockPhase phase = ProgramBlockPhase.activity,
    List<String>? learnedWords,
  }) => PreviewTrial(
    id: 'question_$seed',
    level: level,
    practice: practice,
    condition: '생활 관계',
    text: '연필은 쓰기, 가위는?',
    choices: const ['자르기', '듣기'],
    answer: 0,
  );
}

void main() {
  test('different evaluated demo domains reorder the same activity set', () {
    List<String> composeFor(String? priority) {
      final json = jsonDecode(
        File('assets/mock/screening_completed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      json['recommendations'] = <dynamic>[];
      for (final row in json['domains'] as List) {
        row['level'] = row['domain_id'] == priority
            ? 'demo_practice_suggested'
            : 'demo_example';
      }
      return ProgramJourneyPlan.compose(
        catalogue(),
        ScreeningResult.fromJson(json),
      ).items.map((item) => item.id).toList();
    }

    final baseline = composeFor(null);
    for (final domain in [
      'visuospatial',
      'executive_function',
      'language',
      'semantic_memory',
    ]) {
      final ids = composeFor(domain);
      expect(
        activityItems.firstWhere((item) => item.id == ids.first).domain,
        domain,
      );
      expect(ids.toSet(), baseline.toSet());
      expect(ids.length, 13);
    }
    // A level label on an unassessed domain must not promote it.
    for (final domain in ['episodic_memory', 'processing_speed', 'attention']) {
      expect(composeFor(domain), baseline);
    }
    expect(composeFor('language'), isNot(composeFor('visuospatial')));
  });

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
    'activities start without practice or manual controls; summary and next round retain automatic level',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _Repository();
      final clock = _Clock();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ProgramJourneyScreen(
            repository: repository,
            clock: clock,
            content: _OneType(),
            history: MemoryProgramHistoryRepository(),
            policy: const ProgramPolicy(targetSeconds: 100, minimumTypes: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(findText('인지 프로그램 목록'), findsNothing);
      await _tap(tester, '시작!');
      expect(findText('연습 시작'), findsNothing);
      expect(findText('더 쉽게'), findsNothing);
      expect(findText('조금 더 어렵게'), findsNothing);
      await _tap(tester, '활동 시작');
      for (var i = 0; i < 6; i++) {
        await _tap(tester, '자르기');
        expect(findText('더 쉽게'), findsNothing);
        expect(findText('조금 더 어렵게'), findsNothing);
        await _tap(tester, i == 5 ? '활동 결과 보기' : '다음 문제');
      }
      await _tap(tester, '다음 활동');
      // '수준 1 → 1' 목록 대신 말랑이의 짧은 설명(체험 저장소라 정해진 문장).
      expect(findText('말랑이의 한마디'), findsOneWidget);
      expect(findTextContaining('가지 활동에서'), findsOneWidget);
      expect(findTextContaining('수준'), findsNothing);
      expect(repository.loads, 1);
      await _tap(tester, '새 회차 시작');
      expect(findText('시작!'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'showcase button runs one question per type, skips activity summary, keeps regular history untouched',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final history = MemoryProgramHistoryRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ProgramJourneyScreen(
            repository: _Repository(),
            clock: _Clock(),
            content: _OneType(),
            history: history,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, '시연용');
      // 몇 번째 활동인지는 글('시연 1 / 1') 대신 길 지도(2026-11-30).
      expect(find.bySemanticsLabel('오늘 활동 1개 중 1번째'), findsOneWidget);
      expect(find.byKey(const ValueKey('roadmap_current')), findsOneWidget);
      await _tap(tester, '활동 시작');
      await _tap(tester, '자르기');
      expect(findText('활동 결과 보기'), findsNothing);
      await _tap(tester, '시연 결과 보기');
      expect(findText('활동 완료'), findsNothing);
      expect(findText('시연 완료!'), findsOneWidget);
      expect(findText('맞힘 1 · 틀림 0'), findsOneWidget);
      expect(history.exposures(PreviewKind.analogy), 0);
      await _tap(tester, '처음으로');
      expect(findText('시작!'), findsOneWidget);
      expect(findText('시연용'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
                  builder: (_) => ProgramJourneyScreen(
                    repository: repository,
                    content: _OneType(),
                    history: MemoryProgramHistoryRepository(),
                    policy: const ProgramPolicy(
                      targetSeconds: 100,
                      minimumTypes: 1,
                    ),
                  ),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await _tap(tester, '열기');
      expect(findText('시작!'), findsNothing);
      repository.fail = false;
      await _tap(tester, '다시 불러오기');
      await _tap(tester, '시작!');
      await _tap(tester, '활동 시작');
      await tester.tap(find.byTooltip('활동 나가기'));
      await tester.pumpAndSettle();
      await _tap(tester, '화면으로 돌아가기');
      expect(findTextContaining('테스트 중단'), findsOneWidget);
      await _tap(tester, '이 활동 다시 시작');
      await _tap(tester, '활동 시작');
      await tester.tap(find.byTooltip('활동 나가기'));
      await tester.pumpAndSettle();
      await _tap(tester, '중단하기');
      expect(findText('열기'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = findText(label);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}
