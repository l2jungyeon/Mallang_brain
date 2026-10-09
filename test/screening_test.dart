import 'audio_test_support.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'cdt_test_support.dart';

import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

import 'plan_test_support.dart';

Map<String, dynamic> fixture([String name = 'completed']) =>
    jsonDecode(File('assets/mock/screening_$name.json').readAsStringSync())
        as Map<String, dynamic>;

class ControlledModule implements ScreeningModule {
  int submits = 0;
  final List<Completer<ScreeningResult>> responses = [];
  final List<String> cancelled = [];
  Completer<String>? delayedSubmit;
  @override
  Future<String> submit(SessionInput input) {
    submits++;
    return delayedSubmit?.future ?? Future.value(input.sessionId);
  }

  @override
  Future<ScreeningResult> getStatus(String id) {
    final response = Completer<ScreeningResult>();
    responses.add(response);
    return response.future;
  }

  @override
  Future<void> cancel(String id) async {
    cancelled.add(id);
  }
}

Future<void> finish(ScreeningController c) async {
  await completeClock(c);
  while (c.currentTask != null) {
    await completeAudio(c);
  }
}

Future<void> flush() => Future<void>.delayed(Duration.zero);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async {
    png = await samplePng();
  });
  test('null scores, unassessed domains and partial fixture', () {
    final result = ScreeningResult.fromJson(fixture());
    expect(
      result.tasks.every((t) => t.rawScore == null && t.maxScore == null),
      isTrue,
    );
    expect(
      result.domains.where((d) => d.status == DomainStatus.notEvaluated).length,
      3,
    );
    final partial = ScreeningResult.fromJson(fixture('partial'));
    expect(partial.status, JobStatus.partial);
    expect(partial.tasks.last.status, TaskStatus.insufficientData);
    expect(partial.guidelineStatus, 'failed');
    expect(partial.guideline, isNull);
    expect(partial.tasks.length, 3);
  });
  test(
    'default plan remains three steps and five-task structure is not startable',
    () {
      expect(defaultScreeningPlan.steps.length, 3);
      expect(defaultScreeningPlan.taskCount, 3);
      final validation = validateScreeningPlan(fiveTaskStructurePlan);
      expect(validation.canStart, isFalse);
      expect(validation.errors, contains('trail_making_b capability 미지원'));
      expect(validation.errors, contains('delayed_recall capability 미지원'));
      expect(
        fiveTaskStructurePlan.steps.map((s) => s.stepId),
        containsAllInOrder([
          'delayed_recall_learning',
          'cdt',
          'picture_description',
          'semantic_fluency',
          'trail_making_b',
          'delayed_recall_recall',
        ]),
      );
    },
  );
  test('recall requires learning and records fake monotonic delay only when configured', () {
    final clock = FakePlanClock();
    final invalid = ScreeningPlan(
      id: 'invalid',
      steps: [
        ScreeningStep(
          stepId: 'recall',
          taskType: ScreeningTaskType.delayedRecall,
          phase: ScreeningPhase.recall,
          protocolId: 'demo',
        ),
      ],
    );
    expect(validateScreeningPlan(invalid).canStart, isFalse);
    final timing = DelayedRecallTiming(
      learningCompletedMs: 100,
      protocol: const DelayProtocol(
        targetMs: 500,
        minimumMs: 450,
        maximumMs: 550,
      ),
    );
    timing.recallStartedMs = 620;
    expect(timing.actualDelayMs, 520);
    expect(timing.outOfRange, isFalse);
    final noRange = DelayedRecallTiming(learningCompletedMs: clock.elapsedMs);
    noRange.recallStartedMs = 1000;
    expect(noRange.outOfRange, isNull);
  });
  test('unknown schema, task, job and domain enums rejected', () {
    final schema = fixture()..['schema_version'] = '2';
    expect(() => ScreeningResult.fromJson(schema), throwsFormatException);
    final job = fixture()..['status'] = 'mystery';
    expect(() => ScreeningResult.fromJson(job), throwsFormatException);
    final task = fixture();
    task['task_results'][0]['task_type'] = 'mystery';
    expect(() => ScreeningResult.fromJson(task), throwsFormatException);
    final domain = fixture();
    domain['domains'][0]['status'] = 'mystery';
    expect(() => ScreeningResult.fromJson(domain), throwsFormatException);
  });
  test('missing task becomes partial; missing domain remains unassessed', () {
    final json = fixture();
    (json['task_results'] as List).removeLast();
    (json['domains'] as List).removeAt(0);
    final result = ScreeningResult.fromJson(json);
    expect(result.status, JobStatus.partial);
    expect(result.tasks.length, 3);
    expect(result.tasks.last.status, TaskStatus.notEvaluated);
    expect(result.tasks.last.rawScore, isNull);
    expect(
      result.domains.firstWhere((d) => d.id == 'semantic_memory').status,
      DomainStatus.notEvaluated,
    );
    expect(
      result.domains.firstWhere((d) => d.id == 'visuospatial').status,
      DomainStatus.notEvaluated,
    );
  });
  test('order, double tap, retry, new session reset', () async {
    final module = ControlledModule();
    final c = ScreeningController(
      module,
      audioFactory: fakeAudioController,
      cdtExporter: FakeCdtExporter(png),
    );
    addTearDown(c.dispose);
    c.start();
    final oldSession = c.sessionId;
    c.completeDemo(ScreeningTaskType.pictureDescription);
    expect(c.currentTask, ScreeningTaskType.clockDrawing);
    c.completeDemo(ScreeningTaskType.clockDrawing);
    expect(c.currentTask, ScreeningTaskType.clockDrawing);
    await completeClock(c);
    c.completeDemo(ScreeningTaskType.clockDrawing);
    expect(c.currentTask, ScreeningTaskType.pictureDescription);
    await completeAudio(c);
    await completeAudio(c);
    c.completeDemo(ScreeningTaskType.semanticFluency);
    await flush();
    expect(module.submits, 1);
    expect(c.attempts.every((a) => a.status == InputStatus.completed), isTrue);
    module.responses.last.completeError(StateError('failure'));
    await flush();
    expect(c.stage, SessionStage.error);
    final id = c.analysisId;
    final retry = c.retry();
    final duplicate = c.retry();
    expect(module.responses.length, 2);
    await duplicate;
    module.responses.last.complete(ScreeningResult.fromJson(fixture()));
    await retry;
    expect(c.stage, SessionStage.result);
    expect(module.submits, 1);
    expect(c.analysisId, id);
    c.start();
    expect(c.sessionId, isNot(oldSession));
    expect(c.result, isNull);
    expect(c.analysisId, isNull);
    expect(c.attempts.length, 1);
  });
  test(
    'late result after interruption cannot overwrite a new session',
    () async {
      final module = ControlledModule();
      final c = ScreeningController(
        module,
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(png),
      );
      addTearDown(c.dispose);
      c.start();
      await finish(c);
      await flush();
      final old = module.responses.last;
      c.interrupt();
      expect(c.stage, SessionStage.cancelled);
      c.start();
      old.complete(ScreeningResult.fromJson(fixture()));
      await flush();
      expect(c.stage, SessionStage.collecting);
      expect(c.result, isNull);
      expect(module.cancelled.length, 1);
      c.interrupt();
      expect(c.attempts.last.status, InputStatus.interrupted);
    },
  );
  test(
    'late submit is cancelled; disposed controller ignores responses',
    () async {
      final module = ControlledModule()..delayedSubmit = Completer<String>();
      final c = ScreeningController(
        module,
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(png),
      )..start();
      await finish(c);
      c.dispose();
      module.delayedSubmit!.complete('late_job');
      await flush();
      expect(module.cancelled, ['late_job']);
      expect(module.responses, isEmpty);
    },
  );
}
