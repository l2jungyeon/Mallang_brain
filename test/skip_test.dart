import 'package:flutter/material.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'plan_test_support.dart';
import 'text_finder.dart';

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
    spy,
    plan: fiveTaskQ5DemoPlan,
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
    final recallId = controller.currentAttempt!.id;
    controller.submitRecall(recallId, 'delayed_recall_learning', '우산 사과');
    controller.skipCurrent('picture_description'); // stale: ignored
    expect(controller.currentStep?.stepId, 'cdt');
    controller.skipCurrent('cdt');
    expect(controller.cdt, isNull);
    expect(controller.currentStep?.stepId, 'picture_description');
    controller.skipCurrent('picture_description');
    expect(controller.currentStep?.stepId, 'semantic_fluency');
    await completeAudio(controller);
    controller.submitTmtB(
      controller.currentAttempt!.id,
      const TmtBInput(
        elapsedMs: 90000,
        commissionErrors: 0,
        omissionErrors: 0,
        timedOut: false,
      ),
    );
    controller.submitRecall(recallId, 'delayed_recall_recall', '우산');
    await _settle(controller);
    expect(controller.stage, SessionStage.result);
    expect(spy.submitted!.attempts.map((a) => a.type), [
      ScreeningTaskType.delayedRecall,
      ScreeningTaskType.semanticFluency,
      ScreeningTaskType.trailMakingB,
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

  test(
    'early TMT attempt uploads once and continues to delayed recall',
    () async {
      final spy = _Spy(
        MockScreeningModule(bundle: _Bundle(), delay: Duration.zero),
      );
      final controller = await _controller(spy);
      controller.start();
      final recallId = controller.currentAttempt!.id;
      controller.submitRecall(recallId, 'delayed_recall_learning', '우산 사과');
      for (final step in ['cdt', 'picture_description', 'semantic_fluency']) {
        controller.skipCurrent(step);
      }
      final trailId = controller.currentAttempt!.id;
      const early = TmtBInput.earlyTerminated(
        elapsedMs: 82000,
        commissionErrors: 7,
        omissionErrors: 16,
      );
      controller.submitTmtB(trailId, early);
      controller.submitTmtB(trailId, early);
      expect(controller.currentStep?.stepId, 'delayed_recall_recall');
      expect(controller.tmtBResult, same(early));
      controller.submitRecall(recallId, 'delayed_recall_recall', '우산');
      await _settle(controller);
      final attempts = spy.submitted!.attempts;
      final trail = attempts.singleWhere((a) => a.id == trailId);
      expect(trail.status, InputStatus.completed);
      expect(trail.toMetadataJson()['q5_input'], early.toJson());
      final recall = attempts.singleWhere((a) => a.id == recallId);
      expect(recall.toMetadataJson()['q5_input'], {
        'recall_status': 'completed',
        'immediate_recall_correct': 2,
        'delayed_recall_correct': 1,
      });
    },
  );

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
        screeningPlan: defaultScreeningPlan,
        moduleFactory: (s) => MockScreeningModule(
          scenario: s,
          delay: Duration.zero,
          bundle: _Bundle(),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await revealText(tester, text);
      await tester.ensureVisible(findText(text).first);
      await tester.tap(findText(text).first);
      await tester.pumpAndSettle();
    }

    await tap('검사 시작');
    await tap('검사 시작하기');
    for (var i = 0; i < 3; i++) {
      // 시계 그리기는 연습 중 제목 줄에 '연습 건너뛰기'만 있고, 그다음 화면에서
      // '이 검사 건너뛰기'(2026-11-30: 그림판을 넓히려고 아래 줄을 없앰).
      if (findText('연습 건너뛰기').evaluate().isNotEmpty) {
        await tap('연습 건너뛰기');
      }
      await tap('이 검사 건너뛰기');
    }
    await revealText(tester, '검사 결과');
    expect(findText('검사 결과'), findsWidgets);
    // 건너뛴 검사는 '미실시'까지만(2026-11-30 사용자 요청).
    await revealText(tester, '시계 그리기 · 미실시');
    for (final name in ['시계 그리기', '그림 설명', '동물 이름 말하기']) {
      expect(findText('$name · 미실시'), findsOneWidget);
    }
    expect(findTextContaining('건너뜀'), findsNothing);
    await revealText(tester, '앱 안내 · LLM 생성 아님');
    expect(findText('앱 안내 · LLM 생성 아님'), findsOneWidget);
  });
}

/// 스크롤 대신 쪽을 넘기는 화면: [text] 가 보일 때까지 '다음'을 누른다.
Future<void> revealText(WidgetTester tester, String text) async {
  for (var i = 0; i < 16 && findText(text).evaluate().isEmpty; i++) {
    final next = find.widgetWithText(FilledButton, '다음');
    if (next.evaluate().isEmpty ||
        tester.widget<FilledButton>(next.first).onPressed == null) {
      break;
    }
    await tester.tap(next.first);
    await tester.pumpAndSettle();
  }
}
