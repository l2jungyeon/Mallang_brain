import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/data/placeholder_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'plan_test_support.dart';

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      File(key).readAsString();
}

class _Spy implements ScreeningModule {
  _Spy(this.delegate);
  final ScreeningModule delegate;
  SessionInput? submitted;
  @override
  Future<String> submit(SessionInput input) {
    submitted = input;
    return delegate.submit(input);
  }

  @override
  Future<ScreeningResult> getStatus(String id) => delegate.getStatus(id);
  @override
  Future<void> cancel(String id) => delegate.cancel(id);
}

Future<ScreeningController> _controller(_Spy spy) async {
  final controller = ScreeningController(
    PlaceholderScreeningModule(spy),
    plan: fiveTaskRuntimePlan,
    audioFactory: fakeAudioController,
    cdtExporter: FakeCdtExporter(await samplePng()),
  );
  addTearDown(() async {
    controller.dispose();
    await controller.cleanup;
  });
  return controller;
}

Future<void> _settle(ScreeningController controller) async {
  for (var i = 0; i < 50 && controller.stage == SessionStage.processing; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('skipping recall learning also skips the later recall step', () {
    final run = ScreeningExecution(fiveTaskStructurePlan, FakePlanClock());
    expect(run.skip('cdt'), isNull, reason: 'stale step id is ignored');
    expect(run.skip('delayed_recall_learning'), isNotNull);
    expect(run.current?.stepId, 'cdt');
    for (final id in [
      'cdt',
      'picture_description',
      'semantic_fluency',
      'trail_making_b',
    ]) {
      expect(run.complete(id), isNotNull);
    }
    expect(run.isComplete, isTrue);
    expect(run.skippedTypes, {ScreeningTaskType.delayedRecall});
    expect(run.skipped.map((s) => s.stepId), [
      'delayed_recall_learning',
      'delayed_recall_recall',
    ]);
    expect(run.skipped.every((s) => s.status == InputStatus.skipped), isTrue);
  });

  test('skipped tasks are not uploaded and show as skipped', () async {
    final spy = _Spy(
      MockScreeningModule(bundle: _Bundle(), delay: Duration.zero),
    );
    final controller = await _controller(spy);
    controller.start();
    controller.completeDemo(
      ScreeningTaskType.delayedRecall,
      expectedStepId: 'delayed_recall_learning',
    );
    controller.skipCurrent('picture_description'); // stale: ignored
    expect(controller.currentStep?.stepId, 'cdt');
    controller.skipCurrent('cdt');
    expect(controller.cdt, isNull);
    expect(controller.currentStep?.stepId, 'picture_description');
    controller.skipCurrent('picture_description');
    expect(controller.currentStep?.stepId, 'semantic_fluency');
    await completeAudio(controller);
    controller.completeDemo(
      ScreeningTaskType.trailMakingB,
      expectedStepId: 'trail_making_b',
    );
    controller.completeDemo(
      ScreeningTaskType.delayedRecall,
      expectedStepId: 'delayed_recall_recall',
    );
    await _settle(controller);
    expect(controller.stage, SessionStage.result);
    expect(spy.submitted!.attempts.map((a) => a.type), [
      ScreeningTaskType.semanticFluency,
    ]);
    final byType = {for (final t in controller.result!.tasks) t.type: t};
    expect(byType[ScreeningTaskType.clockDrawing]!.status, TaskStatus.skipped);
    expect(
      byType[ScreeningTaskType.pictureDescription]!.status,
      TaskStatus.skipped,
    );
    expect(
      byType[ScreeningTaskType.semanticFluency]!.status,
      isNot(TaskStatus.skipped),
    );
    expect(
      byType[ScreeningTaskType.trailMakingB]!.status,
      TaskStatus.notEvaluated,
    );
    expect(controller.result!.status, JobStatus.partial);
  });

  test('skipping every task gives a local result without upload', () async {
    final spy = _Spy(
      MockScreeningModule(bundle: _Bundle(), delay: Duration.zero),
    );
    final controller = await _controller(spy);
    controller.start();
    controller.skipCurrent('delayed_recall_learning');
    for (final id in [
      'cdt',
      'picture_description',
      'semantic_fluency',
      'trail_making_b',
    ]) {
      expect(controller.currentStep?.stepId, id);
      controller.skipCurrent(id);
    }
    await _settle(controller);
    expect(controller.stage, SessionStage.result);
    expect(spy.submitted, isNull);
    expect(controller.result!.tasks, hasLength(5));
    expect(controller.result!.tasks.map((t) => t.status).toSet(), {
      TaskStatus.skipped,
    });
    expect(controller.result!.guideline!['provenance'], 'local');
    expect(
      guidelineSourceLabel(controller.result!.guideline!),
      '앱 안내 · LLM 생성 아님',
    );
  });

  test('Bedrock guideline with real model input is accepted and labelled', () {
    final body = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    body['analysis_mode'] = 'mixed';
    body['result_revision'] = List.filled(64, 'b').join();
    body['guideline_status'] = 'succeeded';
    (body['guideline'] as Map<String, dynamic>).addAll({
      'provenance': 'llm',
      'provider': 'bedrock',
      'model': 'anthropic.claude-opus-5-5',
      'input_analysis_mode': 'mixed',
      'analysis_id': body['analysis_id'],
      'result_revision': body['result_revision'],
      'prompt_version': 'result_guideline_ko_v2',
      'schema_version': '1.0',
      'task_notes': [
        {'task_type': 'clock_drawing', 'text': '5점 만점에 5점인 참고 결과예요.'},
      ],
    });
    final result = ScreeningResult.fromJson(body);
    expect(
      guidelineSourceLabel(result.guideline!),
      'Claude(AWS Bedrock) 생성 가이드라인 · 입력은 실제 모델 결과 포함',
    );
  });

  testWidgets('skip button on each task leads to a skipped-only result', (
    tester,
  ) async {
    final png = (await tester.runAsync(samplePng))!;
    await tester.pumpWidget(
      MallangApp(
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(png),
        moduleFactory: (s) => MockScreeningModule(
          scenario: s,
          delay: Duration.zero,
          bundle: _Bundle(),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).first);
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    await tap('검사 시작');
    await tap('데모 검사 시작');
    for (var i = 0; i < 3; i++) {
      await tap('이 검사 건너뛰기');
    }
    expect(find.text('검사 결과'), findsWidgets);
    expect(find.textContaining('미평가 · 건너뜀'), findsNWidgets(3));
    expect(find.text('앱 안내 · LLM 생성 아님'), findsOneWidget);
  });
}
