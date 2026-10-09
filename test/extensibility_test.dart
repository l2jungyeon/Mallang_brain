import 'audio_test_support.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'plan_test_support.dart';
import 'screening_test.dart' show ControlledModule, flush;
import 'widget_test.dart' show FixtureBundle;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'six ordered steps group into five inputs; duplicate completion is ignored',
    () {
      final clock = FakePlanClock()..value = 10000;
      final run = ScreeningExecution(fiveTaskStructurePlan, clock);
      expect(run.current!.phase, ScreeningPhase.learning);
      clock.value += 100;
      run.complete('delayed_recall_learning');
      expect(run.progress, closeTo(1 / 6, .001));
      expect(run.complete('delayed_recall_learning'), isNull);
      expect(run.index, 1);
      for (final id in [
        'cdt',
        'picture_description',
        'semantic_fluency',
        'trail_making_b',
      ]) {
        clock.value += 250;
        run.complete(id);
      }
      expect(run.timing!.learningCompletedMs, 100);
      expect(run.timing!.recallStartedMs, 1100);
      expect(run.timing!.actualDelayMs, 1000);
      expect(run.timing!.outOfRange, isNull);
      clock.value += 50;
      run.complete('delayed_recall_recall');
      expect(run.isComplete, isTrue);
      expect(run.progress, 1);
      expect(run.completed.length, 6);
      final inputs = run.groupedInputs.entries.map((entry) {
        final protocol = fiveTaskStructurePlan.steps
            .firstWhere((s) => s.taskType == entry.key)
            .protocolId;
        return TaskAttempt(
            id: 'session_${entry.key.id}',
            type: entry.key,
            protocolId: protocol,
          )
          ..steps.addAll(entry.value)
          ..status = InputStatus.completed;
      }).toList();
      final input = run.buildInput('session', inputs);
      expect(input.attempts.length, 5);
      expect(input.attempts.first.steps.map((s) => s.phase), [
        'learning',
        'recall',
      ]);
      final encoded = jsonDecode(jsonEncode(input.toMetadataJson()));
      expect(encoded['inputs'][0]['steps'].length, 2);
      expect(encoded['inputs'][0]['protocol_id'], 'demo_delayed_recall_v1');
      expect(
        () => SessionInput('duplicate', [inputs.first, inputs.first]),
        throwsArgumentError,
      );
      final reset = ScreeningExecution(fiveTaskStructurePlan, clock);
      expect(reset.elapsedMs, 0);
      expect(reset.timing, isNull);
      expect(reset.completed, isEmpty);
    },
  );

  test(
    'recall without earlier learning rejected independently of capability',
    () {
      final recall = fiveTaskStructurePlan.steps.last;
      final malformed = ScreeningPlan(id: 'invalid', steps: [recall]);
      expect(
        validateStructure(malformed),
        contains('Recall requires preceding learning'),
      );
      expect(
        () => ScreeningExecution(malformed, FakePlanClock()),
        throwsArgumentError,
      );
      final wrongOrder = ScreeningPlan(
        id: 'wrong',
        steps: [recall, fiveTaskStructurePlan.steps.first],
      );
      expect(validateStructure(wrongOrder), isNotEmpty);
      final empty = ScreeningPlan(id: 'empty', steps: []);
      expect(validateScreeningPlan(empty).canStart, isFalse);
    },
  );

  test(
    'fake clock compares actual delay only to explicitly configured range',
    () {
      final clock = FakePlanClock();
      final run = ScreeningExecution(
        fiveTaskStructurePlan,
        clock,
        delayProtocol: const DelayProtocol(
          targetMs: 500,
          minimumMs: 400,
          maximumMs: 600,
        ),
      );
      run.complete(run.current!.stepId);
      clock.value = 601;
      for (var i = 0; i < 4; i++) {
        run.complete(run.current!.stepId);
      }
      expect(run.timing!.actualDelayMs, 601);
      expect(run.timing!.outOfRange, isTrue);
      final targetOnly = DelayedRecallTiming(
        learningCompletedMs: 0,
        recallStartedMs: 900,
        protocol: const DelayProtocol(targetMs: 500),
      );
      expect(targetOnly.outOfRange, isNull);
    },
  );

  test('unsupported five-task plan cannot collect, retry, or submit', () async {
    final module = ControlledModule();
    final c = ScreeningController(
      module,
      audioFactory: fakeAudioController,
      plan: fiveTaskStructurePlan,
    );
    addTearDown(c.dispose);
    c.start();
    expect(c.canStartPlan, isFalse);
    expect(c.stage, SessionStage.error);
    expect(c.currentAttempt, isNull);
    expect(c.attempts, isEmpty);
    c.completeRecallLearning();
    expect(c.startRecall(), isFalse);
    await c.retry();
    expect(module.submits, 0);
    expect(c.delayedRecallTiming, isNull);
    final mock = MockScreeningModule(delay: Duration.zero);
    final unsupported = TaskAttempt(
      id: 'tmt',
      type: ScreeningTaskType.trailMakingB,
    )..status = InputStatus.completed;
    await expectLater(
      mock.submit(SessionInput('bad', [unsupported])),
      throwsStateError,
    );
  });

  test(
    'controller and Mock use chosen order and count, not enum length',
    () async {
      final plan = ScreeningPlan(
        id: 'demo_reordered',
        steps: [defaultScreeningPlan.steps[2], defaultScreeningPlan.steps[1]],
      );
      final module = MockScreeningModule(
        delay: Duration.zero,
        bundle: FixtureBundle(),
      );
      final c = ScreeningController(
        module,
        audioFactory: fakeAudioController,
        plan: plan,
      )..start();
      addTearDown(c.dispose);
      expect(c.stepCount, 2);
      expect(c.currentTask, ScreeningTaskType.semanticFluency);
      await completeAudio(c);
      expect(c.progress, .5);
      expect(c.currentTask, ScreeningTaskType.pictureDescription);
      await completeAudio(c);
      for (var i = 0; i < 5 && c.stage == SessionStage.processing; i++) {
        await flush();
      }
      expect(c.stage, SessionStage.result);
      expect(c.progress, 1);
      expect(c.result!.tasks.map((t) => t.type), [
        ScreeningTaskType.semanticFluency,
        ScreeningTaskType.pictureDescription,
      ]);
      expect(
        c.result!.domains.firstWhere((d) => d.id == 'visuospatial').status,
        DomainStatus.notEvaluated,
      );
      c.interrupt();
      c.start();
      expect(c.progress, 0);
      expect(c.attempts.length, 1);
    },
  );

  test(
    'expanded results retain missing tasks as unassessed without scores',
    () {
      final json = jsonDecode(
        File('assets/mock/screening_completed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      json['expected_task_types'] = ScreeningTaskType.values
          .map((t) => t.id)
          .toList();
      final result = ScreeningResult.fromJson(json);
      expect(result.tasks.length, 5);
      expect(result.status, JobStatus.partial);
      expect(result.tasks.last.status, TaskStatus.notEvaluated);
      expect(result.tasks.last.attemptId, isNull);
      expect(result.tasks.last.rawScore, isNull);
      final complete = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
      (complete['task_results'] as List).addAll([
        {
          'task_type': 'trail_making_b',
          'attempt_id': 'tmt',
          'status': 'succeeded',
        },
        {
          'task_type': 'delayed_recall',
          'attempt_id': 'recall',
          'status': 'succeeded',
        },
      ]);
      complete['domains'][4] = {
        'domain_id': 'episodic_memory',
        'status': 'evaluated',
        'level': 'demo_example',
        'supporting_tasks': ['delayed_recall'],
      };
      final expanded = ScreeningResult.fromJson(complete);
      expect(expanded.status, JobStatus.succeeded);
      expect(expanded.domains[4].status, DomainStatus.evaluated);
    },
  );
}
