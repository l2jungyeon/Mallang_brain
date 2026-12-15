import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/programs/adaptive_content.dart';
import 'package:mallang_brain/features/programs/adaptive_program.dart';
import 'package:mallang_brain/features/programs/adaptive_session.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_controller.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_screen.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

import 'training_test_support.dart';
import 'text_finder.dart';

class ProgramClock implements MonotonicClock {
  int now = 0;
  @override
  int get elapsedMs => now;
}

ProgramActivity activity(PreviewKind kind) =>
    programActivities.firstWhere((a) => a.kind == kind);
List<ProgramSummary> programs() =>
    (jsonDecode(File('assets/mock/programs.json').readAsStringSync()) as List)
        .map((j) => ProgramSummary.fromJson(j as Map<String, dynamic>))
        .toList();
ScreeningResult fixture(String? focus) {
  final json = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  json['recommendations'] = [];
  for (final d in json['domains'] as List) {
    d['level'] = d['domain_id'] == focus
        ? 'demo_practice_suggested'
        : 'demo_example';
  }
  return ScreeningResult.fromJson(json);
}

PracticeRecord record(
  PreviewKind kind,
  int i, {
  bool correct = true,
  int level = 0,
  bool practice = false,
  bool target = true,
  PreviewResponseStatus status = PreviewResponseStatus.answered,
  String? contentId,
  int responseMs = 100,
}) => PracticeRecord(
  id: 'record_$i',
  sessionId: 's',
  blockId: 'b',
  kind: kind,
  observation: PreviewObservation(
    trial: i,
    condition: 'test',
    elapsedMs: responseMs,
    correct: correct,
    contentId: contentId ?? 'content_$i',
    level: level,
    practice: practice,
    target: target,
    status: status,
    responseMs: responseMs,
  ),
);
void response(QuizPreviewController c, ProgramClock clock) {
  for (var i = 0; i < 200 && c.stage != PreviewStage.response; i++) {
    c.acknowledgeFrame(c.revision);
    if (c.stage == PreviewStage.learning && c.trial.manualLearning) {
      c.completeStudy();
    } else if (c.spec.kind == PreviewKind.matrixRotation &&
        c.stage == PreviewStage.learning) {
      c.completePatternLearning();
    } else {
      clock.now += 4000;
      c.tick();
    }
  }
  expect(c.stage, PreviewStage.response);
  c.acknowledgeFrame(c.revision);
}

/// 세션의 모든 블록을 실제 컨트롤러로 정답 처리하며 끝까지 진행한다.
void runSessionToEnd(AdaptiveProgramSession s, ProgramClock clock) {
  while (!s.completed) {
    final a = s.block.activity;
    final c = QuizPreviewController(
      a.spec,
      clock: clock,
      suppliedTrials: s.trials,
      nextTrial: s.makeTrial,
      onObservation: s.observe,
      onLearningTrialCompleted: s.learnedTrial,
      onResponsePresented: s.responsePresented,
      protocol: const PreviewProtocol(
        limitGeneralResponses: false,
        responseMs: 12000,
      ),
    );
    c.start();
    for (
      var guard = 0;
      guard < 1000 && c.stage != PreviewStage.completed;
      guard++
    ) {
      if (c.stage == PreviewStage.ready) c.start();
      if (c.stage == PreviewStage.feedback) {
        c.next();
        continue;
      }
      c.acknowledgeFrame(c.revision);
      if (c.stage != PreviewStage.response) {
        if (c.stage == PreviewStage.learning && c.trial.manualLearning) {
          c.completeStudy();
        } else if (a.kind == PreviewKind.matrixRotation &&
            c.stage == PreviewStage.learning) {
          c.completePatternLearning();
        } else {
          clock.now += 4000;
          c.tick();
        }
        continue;
      }
      if (completeAddedTraining(c)) {
        // Interactive new types must meet their real completion conditions.
      } else if (a.kind == PreviewKind.freeRecall) {
        c.recall(c.trial.learning.join(' '));
      } else if (a.kind == PreviewKind.pairedRecall) {
        c.recall(c.trial.answerText!);
      } else if (a.kind == PreviewKind.corsi) {
        for (final p in c.expectedSequence) {
          c.tapPosition(p);
        }
      } else if (a.kind == PreviewKind.tower) {
        var solved = false;
        for (var from = 0; from < 3 && !solved; from++) {
          for (var to = 0; to < 3 && !solved; to++) {
            if (from == to ||
                c.pegs[from].isEmpty ||
                c.pegs[to].length >= towerCapacities[to]) {
              continue;
            }
            final next = [
              for (final p in c.pegs) [...p],
            ];
            next[to].add(next[from].removeLast());
            if (jsonEncode(next) == jsonEncode(c.trial.goal)) {
              c.tapPeg(from);
              c.tapPeg(to);
              solved = true;
            }
          }
        }
        expect(solved, true);
      } else if (c.trial.go) {
        c.choose(c.trial.answer!);
      } else {
        clock.now += 12000;
        c.tick();
      }
    }
    expect(c.stage, PreviewStage.completed, reason: a.id);
    c.dispose();
    s.finishBlock();
  }
}

void main() {
  test('slow history shortens next blocks, fast history does not force all twenty types', () {
    final slow = MemoryProgramHistoryRepository();
    final fast = MemoryProgramHistoryRepository();
    for (final a in programActivities) {
      slow.finishBlock(a.id, a, 240);
      fast.finishBlock(a.id, a, 45);
    }
    final p = AdaptiveProgramPlan.compose(
      programs(),
      fixture('language'),
      slow,
    );
    expect(p.expectedSeconds, lessThanOrEqualTo(900));
    expect(p.blocks.any((b) => b.effectiveTrials < b.activity.trials), true);
    expect(p.blocks.map((b) => b.activity.domain).toSet(), domainIds.toSet());
    final quick = AdaptiveProgramPlan.compose(programs(), null, fast);
    expect(
      quick.blocks.map((b) => b.activity.kind).toSet().length,
      lessThanOrEqualTo(12),
    );
  });
  test('sessions omit practice; memory learning is required and stays fixed after automatic promotion', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.freeRecall);
    final s = AdaptiveProgramSession(
      AdaptiveProgramPlan(
        [
          ProgramBlock(
            'learn',
            a,
            phase: ProgramBlockPhase.learning,
            memoryKey: 'm',
          ),
          ProgramBlock(
            'recall',
            a,
            phase: ProgramBlockPhase.recall,
            memoryKey: 'm',
            requires: 'learn',
          ),
        ],
        {},
        120,
      ),
      h,
    );
    addTearDown(s.dispose);
    expect(s.trials.length, 1);
    expect(s.trials.every((t) => !t.practice && t.learningOnly), true);
    final main = s.trials.first;
    s.learnedTrial(
      stampTrial(main, id: main.id, level: main.level, practice: true),
    );
    expect(s.memories, isEmpty);
    expect(() => s.finishBlock(), throwsStateError);
    final a2 = activity(PreviewKind.recognition);
    h.setLevel(a2, 1);
    final recognition = AdaptiveProgramSession(
      AdaptiveProgramPlan(
        [ProgramBlock('recognition', activity(PreviewKind.recognition))],
        {},
        100,
      ),
      h,
    );
    addTearDown(recognition.dispose);
    final first = recognition.makeTrial(0);
    expect(first.level, 1);
    recognition.learnedTrial(first);
    for (var i = 0; i < 10; i++) {
      recognition.difficulty.accept(a2, record(a2.kind, 1000 + i, level: 1));
    }
    final next = recognition.makeTrial(1);
    expect(next.level, 1);
    expect(next.learning, first.learning);
    expect(next.recallOnly, true);
    expect(h.level(PreviewKind.recognition), 2);
  });
  test('generated temporal trials adapt; no-go successes cannot mask failed targets', () {
    final a = activity(PreviewKind.goNoGo);
    final h = MemoryProgramHistoryRepository();
    final d = DifficultyController(h);
    const bank = LocalProgramContentRepository();
    for (var i = 0; i < 10; i++) {
      final t = bank.create(a, 0, i);
      d.accept(a, record(a.kind, i, contentId: t.id, target: t.go));
    }
    expect(h.level(a.kind), 1);
    final h2 = MemoryProgramHistoryRepository();
    final d2 = DifficultyController(
      h2,
      policy: const ProgramPolicy(promoteWindows: 1),
    );
    for (var i = 0; i < 30; i++) {
      d2.accept(a, record(a.kind, i, target: false));
    }
    for (var i = 30; i < 32; i++) {
      d2.accept(a, record(a.kind, i, target: true, correct: false));
    }
    expect(h2.level(a.kind), 0);
  });

  test('all twenty generated types execute directly without practice and preserve deferred recall', () {
    final memory = activity(PreviewKind.freeRecall);
    final blocks = <ProgramBlock>[
      ProgramBlock(
        'learn',
        memory,
        phase: ProgramBlockPhase.learning,
        memoryKey: 'm',
      ),
      for (final a in programActivities.where(
        (a) => a.kind != PreviewKind.freeRecall,
      ))
        ProgramBlock(a.id, a),
      ProgramBlock(
        'recall',
        memory,
        phase: ProgramBlockPhase.recall,
        memoryKey: 'm',
        requires: 'learn',
      ),
    ];
    final clock = ProgramClock();
    final h = MemoryProgramHistoryRepository();
    final s = AdaptiveProgramSession(
      AdaptiveProgramPlan(blocks, {}, 900),
      h,
      clock: clock,
    );
    addTearDown(s.dispose);
    runSessionToEnd(s, clock);
    expect(
      s.records
          .where((r) => !r.observation.practice)
          .map((r) => r.kind)
          .toSet(),
      PreviewKind.values.toSet(),
    );
    expect(s.records.where((r) => r.observation.practice), isEmpty);
    expect(s.records.every((r) => r.success != false), true);
    expect(s.memories['m']!.actualDelayMs, greaterThan(0));
    expect(s.records.map((r) => r.id).toSet().length, s.records.length);
  });

  test('showcase plan runs the six chosen types once each, in order, across six domains', () {
    final plan = AdaptiveProgramPlan.showcasePlan();
    expect(plan.showcase, isTrue);
    expect(showcaseKinds, hasLength(6));
    expect(plan.blocks.map((b) => b.activity.kind), showcaseKinds);
    expect(
      plan.blocks.every(
        (b) => b.effectiveTrials == 1 && b.phase == ProgramBlockPhase.activity,
      ),
      isTrue,
    );
    expect(plan.blocks.map((b) => b.activity.domain).toSet(), hasLength(6));
    expect(plan.expectedSeconds, 6 * 20);

    final clock = ProgramClock();
    final s = AdaptiveProgramSession(
      plan,
      MemoryProgramHistoryRepository(),
      clock: clock,
    );
    addTearDown(s.dispose);
    runSessionToEnd(s, clock);
    expect(s.records.map((r) => r.kind), showcaseKinds);
  });
  test('showcase plan skips unsupported kinds and splits delayed recall into learn and recall', () {
    final supported = programActivities
        .where((a) => a.kind != PreviewKind.stroop)
        .toList();
    final plan = AdaptiveProgramPlan.showcasePlan(
      activities: supported,
      kinds: const [
        PreviewKind.analogy,
        PreviewKind.stroop,
        PreviewKind.freeRecall,
        PreviewKind.corsi,
      ],
    );
    expect(plan.blocks.map((b) => b.id), [
      'showcase_freeRecall_learn',
      'showcase_analogy',
      'showcase_corsi',
      'showcase_freeRecall_recall',
    ]);
    expect(plan.expectedSeconds, 3 * 20);
    final clock = ProgramClock();
    final s = AdaptiveProgramSession(
      plan,
      MemoryProgramHistoryRepository(),
      clock: clock,
    );
    addTearDown(s.dispose);
    runSessionToEnd(s, clock);
    expect(s.memories.values.single.actualDelayMs, greaterThan(0));
    expect(
      () => AdaptiveProgramPlan.showcasePlan(
        activities: supported,
        kinds: const [PreviewKind.stroop],
      ),
      throwsStateError,
    );
  });
  test('focus changes selected activities and proportion, all domains still covered', () {
    final history = MemoryProgramHistoryRepository();
    final visual = AdaptiveProgramPlan.compose(
      programs(),
      fixture('visuospatial'),
      history,
    );
    final language = AdaptiveProgramPlan.compose(
      programs(),
      fixture('language'),
      history,
    );
    Set<PreviewKind> kinds(AdaptiveProgramPlan p) =>
        p.blocks.map((b) => b.activity.kind).toSet();
    expect(kinds(visual), isNot(kinds(language)));
    expect(
      visual.blocks.where((b) => b.activity.domain == 'visuospatial').length,
      greaterThan(1),
    );
    expect(
      language.blocks.where((b) => b.activity.domain == 'language').length,
      greaterThan(1),
    );
    expect(
      visual.blocks.map((b) => b.activity.domain).toSet(),
      domainIds.toSet(),
    );
    expect(visual.expectedSeconds, inInclusiveRange(800, 900));
    expect(visual.blocks.map((b) => b.id).toSet().length, visual.blocks.length);
    expect(kinds(visual).length, lessThan(20));
  });
  test(
    'unassessed, absent and unsupported-task results do not create priority',
    () {
      final history = MemoryProgramHistoryRepository();
      for (final domain in [
        'episodic_memory',
        'attention',
        'processing_speed',
      ]) {
        expect(
          AdaptiveProgramPlan.compose(
            programs(),
            fixture(domain),
            history,
          ).focusDomains,
          isEmpty,
        );
      }
      expect(
        AdaptiveProgramPlan.compose(programs(), null, history).focusDomains,
        isEmpty,
      );
      final unsupported = ScreeningResult(
        analysisId: 'x',
        status: JobStatus.succeeded,
        tasks: [],
        domains: [
          const DomainResult(
            'language',
            DomainStatus.evaluated,
            'demo_practice_suggested',
            supportingTasks: [ScreeningTaskType.pictureDescription],
          ),
        ],
        guidelineStatus: 'failed',
        guideline: null,
      );
      expect(
        AdaptiveProgramPlan.compose(
          programs(),
          unsupported,
          history,
        ).focusDomains,
        isEmpty,
      );
      expect(
        () => AdaptiveProgramPlan.compose([], null, history),
        throwsStateError,
      );
      final limited = AdaptiveProgramPlan.compose(
        programs(),
        null,
        history,
        activities: [activity(PreviewKind.analogy)],
      );
      expect(limited.blocks.single.activity.kind, PreviewKind.analogy);
    },
  );
  test('rotation across rounds can select every supported type including Korean DRM', () {
    final h = MemoryProgramHistoryRepository();
    final seen = <PreviewKind>{};
    for (var i = 0; i < 12; i++) {
      final plan = AdaptiveProgramPlan.compose(programs(), null, h);
      for (final b in plan.blocks) {
        seen.add(b.activity.kind);
        if (b.phase != ProgramBlockPhase.learning) {
          h.finishBlock('$i:${b.id}', b.activity, 100);
        }
      }
    }
    expect(seen, PreviewKind.values.toSet());
  });
  test('generated levels change stimuli with valid answers and attainable tower goals', () {
    const bank = LocalProgramContentRepository();
    expect(
      bank.supported.map((a) => a.kind).toSet(),
      PreviewKind.values.toSet(),
    );
    for (final a in bank.supported) {
      final signatures = <String>{};
      for (var level = 0; level <= a.maxLevel; level++) {
        for (var seed = 0; seed < 12; seed++) {
          final t = bank.create(a, level, seed);
          signatures.add(t.id);
          expect(t.level, level);
          expect(t.id, isNotEmpty);
          if (t.choices.isNotEmpty) {
            expect(t.answer, inInclusiveRange(0, t.choices.length - 1));
          }
          if (a.kind == PreviewKind.matrixRotation) {
            expect(t.cells.toSet().length, t.cells.length);
            expect(
              t.cells.every((i) => i >= 0 && i < t.matrixSize * t.matrixSize),
              isTrue,
            );
            final rotated = [
              for (final i in t.referenceCells)
                (i % t.matrixSize) * t.matrixSize +
                    t.matrixSize -
                    1 -
                    i ~/ t.matrixSize,
            ]..sort();
            final actual = t.cells.toList()..sort();
            expect(actual == rotated, false); // independent list instances
            expect(
              actual,
              t.answer == 0 ? equals(rotated) : isNot(equals(rotated)),
            );
          }
          if (a.kind == PreviewKind.tower) {
            expect(
              towerGoals(level + 1).map(jsonEncode),
              contains(jsonEncode(t.goal)),
            );
            for (var peg = 0; peg < 3; peg++) {
              expect(
                t.goal[peg].length,
                lessThanOrEqualTo(towerCapacities[peg]),
              );
            }
            for (var earlier = 1; earlier < level + 1; earlier++) {
              expect(
                towerGoals(earlier).map(jsonEncode),
                isNot(contains(jsonEncode(t.goal))),
              );
            }
          }
        }
      }
      if (a.maxLevel > 0) expect(signatures.length, greaterThan(1));
    }
    expect(bank.create(activity(PreviewKind.corsi), 0, 0).sequence.length, 1);
    expect(
      bank.create(activity(PreviewKind.recognition), 0, 0).learning.length,
      1,
    );
    expect(bank.create(activity(PreviewKind.analogy), 0, 0).choices.length, 2);
    expect(
      bank.create(activity(PreviewKind.digitSymbol), 0, 0).choices.length,
      2,
    );
  });
  test('two independent success windows promote; insufficient, duplicate and practice evidence do not', () {
    final h = MemoryProgramHistoryRepository();
    var d = DifficultyController(h);
    final a = activity(PreviewKind.matrixRotation);
    for (var i = 0; i < 5; i++) {
      d.accept(a, record(a.kind, i, responseMs: 60000));
    }
    expect(h.level(a.kind), 0);
    // A later session/controller continues the first window, not a fresh aggregate.
    d = DifficultyController(h);
    for (var i = 5; i < 10; i++) {
      d.accept(a, record(a.kind, i, responseMs: 60000));
    }
    expect(h.level(a.kind), 1);
    expect(h.level(PreviewKind.corsi), 0);
    d.accept(a, record(a.kind, 9));
    expect(h.records(a.kind).length, 10);
    for (var i = 10; i < 30; i++) {
      d.accept(a, record(a.kind, i, level: 1, practice: true));
    }
    expect(h.level(a.kind), 1);
    for (var i = 30; i < 45; i++) {
      d.accept(a, record(a.kind, i, level: 1, contentId: 'same'));
    }
    expect(h.level(a.kind), 1);
  });
  test('unknown, skip, timeout and interruption are excluded from error rate; answered errors lower', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.corsi);
    h.setLevel(a, 1);
    final d = DifficultyController(h);
    var n = 0;
    for (final status in [
      PreviewResponseStatus.skipped,
      PreviewResponseStatus.timedOut,
      PreviewResponseStatus.interrupted,
    ]) {
      for (var i = 0; i < 8; i++) {
        d.accept(
          a,
          record(a.kind, n++, level: 1, correct: false, status: status),
        );
      }
    }
    expect(h.level(a.kind), 1);
    for (var i = 0; i < 5; i++) {
      d.accept(
        a,
        record(
          a.kind,
          n++,
          level: 1,
          correct: false,
          status: PreviewResponseStatus.unknown,
        ),
      );
    }
    expect(h.level(a.kind), 1);
    final unknown = h
        .records(a.kind)
        .where((r) => r.observation.status == PreviewResponseStatus.unknown);
    expect(unknown.length, 5);
    for (var i = 0; i < 5; i++) {
      d.accept(a, record(a.kind, n++, level: 1, correct: i >= 3));
    }
    expect(h.level(a.kind), 0);
  });
  test('answered error-rate boundaries hold at forty percent, lower at sixty and promote after two low-error windows', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.mentalRotation);
    h.setLevel(a, 1);
    final d = DifficultyController(h);
    var n = 0;
    for (var i = 0; i < 4; i++) {
      d.accept(a, record(a.kind, n++, level: 1, correct: i >= 2));
    }
    expect(h.level(a.kind), 1); // Too few answers.
    d.accept(a, record(a.kind, n++, level: 1));
    expect(h.level(a.kind), 1); // 2/5 incorrect: keep the level.
    for (var i = 0; i < 5; i++) {
      d.accept(a, record(a.kind, n++, level: 1, correct: i >= 3));
    }
    expect(h.level(a.kind), 0); // 3/5 incorrect: lower one step.
    for (var window = 0; window < 2; window++) {
      for (var i = 0; i < 5; i++) {
        d.accept(a, record(a.kind, n++, correct: i != 0, responseMs: 180000));
      }
      expect(h.level(a.kind), window == 0 ? 0 : 1);
    }
    // Independent activity levels and supported ceiling/floor are respected.
    expect(h.level(PreviewKind.corsi), 0);
    final fixed = activity(PreviewKind.simpleReaction);
    for (var i = 0; i < 10; i++) {
      d.accept(fixed, record(fixed.kind, n++));
    }
    expect(h.level(fixed.kind), 0);
  });
  test('automatic error-rate changes apply to the next new question with no practice trials', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.mentalRotation);
    final s = AdaptiveProgramSession(
      AdaptiveProgramPlan([ProgramBlock('rotation', a)], {}, 100),
      h,
      policy: const ProgramPolicy(promoteWindows: 1),
    );
    addTearDown(s.dispose);
    expect(s.trials.length, a.trials);
    expect(s.trials.every((t) => !t.practice && t.level == 0), true);
    for (var i = 0; i < 5; i++) {
      s.observe(record(a.kind, i).observation);
    }
    expect(s.makeTrial(5).level, 1);
    for (var i = 5; i < 10; i++) {
      s.observe(record(a.kind, i, level: 1, correct: false).observation);
    }
    expect(s.makeTrial(10).level, 0);
  });
  test('inhibition needs both conditions and uses proportions for long unbalanced windows', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.goNoGo);
    final d = DifficultyController(h);
    for (var i = 0; i < 20; i++) {
      d.accept(a, record(a.kind, i, target: false));
    }
    expect(h.level(a.kind), 0);
    for (var i = 20; i < 22; i++) {
      d.accept(a, record(a.kind, i, target: true, correct: false));
    }
    expect(
      h.level(a.kind),
      0,
    ); // at most one success window, not 4/5 on every incoming row
    for (var i = 22; i < 27; i++) {
      d.accept(a, record(a.kind, i, target: i.isEven, correct: i < 24));
    }
    expect(h.level(a.kind), 0);
  });
  test('self paced responses survive minutes and stale revisions cannot answer next trial', () {
    final clock = ProgramClock();
    final a = activity(PreviewKind.stroop);
    final t = const LocalProgramContentRepository().create(a, 0, 0);
    final c = QuizPreviewController(
      a.spec,
      clock: clock,
      suppliedTrials: [t, t],
      protocol: const PreviewProtocol(
        limitGeneralResponses: false,
        responseMs: 12000,
      ),
    );
    addTearDown(c.dispose);
    c.start();
    response(c, clock);
    final revision = c.revision;
    clock.now += 180000;
    c.tick();
    expect(c.stage, PreviewStage.response);
    c.choose(t.answer!, expectedRevision: revision);
    expect(c.observations.single.correct, true);
    expect(c.observations.single.responseMs, 180000);
    c.next();
    response(c, clock);
    c.choose(t.answer!, expectedRevision: revision);
    expect(c.observations.length, 1);
    c.dismiss(PreviewResponseStatus.skipped);
    expect(c.observations.last.correct, isNull);
    c.interrupt();
    c.tick();
    expect(c.observations.length, 2);
  });
  test('learning, intervening tasks and recall share content and measure actual delay', () {
    final clock = ProgramClock();
    final a = activity(PreviewKind.freeRecall);
    final plan = AdaptiveProgramPlan(
      [
        ProgramBlock(
          'learn',
          a,
          phase: ProgramBlockPhase.learning,
          memoryKey: 'm',
        ),
        ProgramBlock('middle', activity(PreviewKind.analogy)),
        ProgramBlock(
          'recall',
          a,
          phase: ProgramBlockPhase.recall,
          memoryKey: 'm',
          requires: 'learn',
        ),
      ],
      {},
      300,
    );
    final h = MemoryProgramHistoryRepository();
    final s = AdaptiveProgramSession(plan, h, clock: clock);
    addTearDown(s.dispose);
    expect(() => s.finishBlock(), throwsStateError);
    clock.now = 500;
    s.learned(['사과']);
    s.finishBlock();
    clock.now = 100500;
    s.finishBlock();
    expect(s.trials.single.learning, ['사과']);
    expect(s.trials.single.recallOnly, true);
    clock.now = 150500;
    s.responsePresented();
    clock.now += 1000;
    s.responsePresented();
    expect(s.memories['m']!.actualDelayMs, 150000);
    s.finishBlock();
    expect(s.completed, true);
    s.finishBlock();
    final next = AdaptiveProgramSession(
      AdaptiveProgramPlan(
        [ProgramBlock('one', activity(PreviewKind.analogy))],
        {},
        100,
      ),
      h,
      clock: clock,
    );
    addTearDown(next.dispose);
    expect(next.memories, isEmpty);
    expect(next.id, isNot(s.id));
    expect(
      () => AdaptiveProgramSession(
        AdaptiveProgramPlan([plan.blocks.last], {}, 100),
        h,
      ),
      throwsStateError,
    );
    expect(
      () => const LocalProgramContentRepository().create(
        a,
        0,
        0,
        phase: ProgramBlockPhase.recall,
      ),
      throwsStateError,
    );
  });
  test('duration history adjusts next plan, while elapsed 15 minutes does not terminate a session', () {
    final h = MemoryProgramHistoryRepository();
    final a = activity(PreviewKind.analogy);
    expect(h.estimateSeconds(a), 100);
    h.finishBlock('b', a, 180);
    h.finishBlock('b', a, 1);
    expect(h.exposures(a.kind), 1);
    expect(h.estimateSeconds(a), 180);
    final clock = ProgramClock();
    final p = AdaptiveProgramPlan.compose(programs(), null, h);
    final s = AdaptiveProgramSession(p, h, clock: clock);
    addTearDown(s.dispose);
    clock.now = 3600000;
    expect(s.completed, false);
    expect(s.index, 0);
    final old = s.trials.first;
    s.observe(
      PreviewObservation(
        trial: 1,
        condition: 'test',
        elapsedMs: 5,
        contentId: old.id,
        practice: true,
      ),
    );
    s.restartBlock();
    expect(s.attempt, 1);
    expect(s.records.length, 1);
  });

  for (final kind in [
    PreviewKind.simpleReaction,
    PreviewKind.digitSymbol,
    PreviewKind.spatialCue,
  ]) {
    testWidgets(
      '${kind.name} response buttons stay fixed across rendered phases, large text',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final clock = ProgramClock();
        final a = activity(kind);
        final t = const LocalProgramContentRepository().create(a, 0, 0);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: QuizPreviewScreen(
              spec: a.spec,
              training: true,
              clock: clock,
              suppliedTrials: [t],
              protocol: const PreviewProtocol(
                limitGeneralResponses: false,
                responseMs: 12000,
              ),
            ),
          ),
        );
        await tester.ensureVisible(findText('활동 시작'));
        await tester.tap(findText('활동 시작'));
        await tester.pump();
        final button = find.byKey(const ValueKey('preview_choice_0'));
        final position = tester.getRect(button);
        expect(button.hitTestable(), findsOneWidget);
        for (
          var i = 0;
          i < 4 &&
              find
                  .byKey(const ValueKey('preview_phase_response'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          clock.now += 3000;
          await tester.pump(const Duration(milliseconds: 25));
          expect(tester.getRect(button), position);
          expect(tester.takeException(), isNull);
        }
        expect(
          find.byKey(const ValueKey('preview_phase_response')),
          findsOneWidget,
        );
        clock.now += 30000;
        await tester.pump(const Duration(milliseconds: 25));
        expect(tester.getRect(button), position);
        await tester.tap(button);
        await tester.pump();
        // 두뇌 활동 결과 상자: '맞았어요!' 아래 정답·반응 속도(2026-11-30).
        expect(findText('맞았어요!'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
