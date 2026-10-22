import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/data/placeholder_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      File(key).readAsString();
}

class _Spy implements ScreeningModule, SessionRequestLifecycle {
  _Spy(this.delegate);
  final ScreeningModule delegate;
  SessionInput? submitted;
  bool released = false;
  @override
  Future<String> submit(SessionInput input) {
    submitted = input;
    return delegate.submit(input);
  }

  @override
  Future<ScreeningResult> getStatus(String id) => delegate.getStatus(id);
  @override
  Future<void> cancel(String id) => delegate.cancel(id);
  @override
  Future<void> releaseSession(String id) async {
    released = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'five demo tasks reach partial result; only collected assets are analyzed',
    () async {
      final spy = _Spy(
        MockScreeningModule(bundle: _Bundle(), delay: Duration.zero),
      );
      final module = PlaceholderScreeningModule(spy);
      final controller = ScreeningController(
        module,
        plan: fiveTaskRuntimePlan,
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(await samplePng()),
      );
      addTearDown(() async {
        controller.dispose();
        await controller.cleanup;
      });
      expect(validateScreeningPlan(fiveTaskStructurePlan).canStart, isFalse);
      controller.start();
      expect(controller.stage, SessionStage.collecting);
      controller.completeDemo(
        ScreeningTaskType.delayedRecall,
        expectedStepId: 'delayed_recall_learning',
      );
      await completeClock(controller);
      await completeAudio(controller);
      await completeAudio(controller);
      controller.completeDemo(
        ScreeningTaskType.trailMakingB,
        expectedStepId: 'trail_making_b',
      );
      controller.completeDemo(
        ScreeningTaskType.delayedRecall,
        expectedStepId: 'delayed_recall_recall',
      );
      for (
        var i = 0;
        i < 50 && controller.stage == SessionStage.processing;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(controller.stage, SessionStage.result);
      expect(controller.progress, 1);
      expect(spy.submitted!.attempts.map((a) => a.type), [
        ScreeningTaskType.clockDrawing,
        ScreeningTaskType.pictureDescription,
        ScreeningTaskType.semanticFluency,
      ]);
      expect(controller.attempts.length, 5);
      expect(controller.result!.tasks.length, 5);
      expect(controller.result!.status, JobStatus.partial);
      expect(
        controller.result!.tasks
            .where((t) => t.status == TaskStatus.notEvaluated)
            .length,
        2,
      );
      expect(
        controller.result!.domains
            .firstWhere((d) => d.id == 'episodic_memory')
            .status,
        DomainStatus.notEvaluated,
      );
      controller.start();
      await controller.cleanup;
      expect(spy.released, isTrue);
      expect(controller.result, isNull);
    },
  );

  test(
    'HTTP projection does not convert transport failure to Mock success',
    () async {
      final module = PlaceholderScreeningModule(_FailingModule());
      final a = TaskAttempt(id: 'a', type: ScreeningTaskType.clockDrawing)
        ..status = InputStatus.completed;
      await expectLater(
        module.submit(SessionInput('s', [a])),
        throwsStateError,
      );
    },
  );
}

class _FailingModule implements ScreeningModule {
  @override
  Future<String> submit(SessionInput input) async =>
      throw StateError('Network failure');
  @override
  Future<void> cancel(String id) async {}
  @override
  Future<ScreeningResult> getStatus(String id) async =>
      ScreeningResult.fromJson(
        jsonDecode(
          File('assets/mock/screening_completed.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      );
}
