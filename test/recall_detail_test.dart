import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/screening/data/api_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'http_test_support.dart';

const _recall = ScreeningTaskType.delayedRecall;
const _protocol = 'demo_delayed_recall_v1';
const _previewUrl = String.fromEnvironment('TEST_RECALL_PREVIEW_URL');
const _plan = ScreeningPlan(
  id: 'recall_detail_fixture',
  demoOnly: true,
  collectsQ5: true,
  steps: [
    ScreeningStep(
      stepId: 'learning',
      taskType: _recall,
      phase: ScreeningPhase.learning,
      protocolId: _protocol,
    ),
    ScreeningStep(
      stepId: 'recall',
      taskType: _recall,
      phase: ScreeningPhase.recall,
      protocolId: _protocol,
      requires: ['learning'],
    ),
  ],
);

class _Recorder implements ScreeningModule {
  final inputs = <SessionInput>[];
  final pending = Completer<String>();

  @override
  Future<String> submit(SessionInput input) {
    inputs.add(input);
    return pending.future;
  }

  @override
  Future<ScreeningResult> getStatus(String analysisId) =>
      throw StateError('No analysis was scheduled');

  @override
  Future<void> cancel(String analysisId) async {}
}

void _respond(ScreeningController controller, String answer) =>
    controller.submitRecall(
      controller.currentAttempt!.id,
      controller.currentStep!.stepId,
      answer,
    );

void main() {
  test('detail is independent of existing exact-match score and limits', () {
    expect(countDemoRecallWords('우산，사과。우산;포도'), 2);
    expect(countDemoRecallWords('사과\uFEFF기차'), 2);
    expect(countDemoRecallWords('우산\u0085사과 연필'), 1);
    expect(RecallDetailInput.accepts(''), isTrue);
    expect(RecallDetailInput.accepts('a' * 1025), isFalse);
    expect(RecallDetailInput.accepts('한' * 683), isFalse);
    expect(RecallDetailInput.accepts('a ' * 251), isFalse);
  });

  for (final collect in [false, true]) {
    test('only opted-in collection keeps both responses ($collect)', () {
      final module = _Recorder();
      final controller = ScreeningController(
        module,
        plan: _plan,
        collectRecallDetail: collect,
      )..start();
      _respond(controller, '우산 우산 사과 포도');
      final attempt = controller.currentAttempt!;
      expect(attempt.recallDetail, isNull);
      _respond(controller, '사과 기차');
      expect(module.inputs.single.attempts.single, same(attempt));
      expect(attempt.q5Input, {
        'recall_status': 'completed',
        'immediate_recall_correct': 2,
        'delayed_recall_correct': 2,
      });
      expect(
        attempt.recallDetail?.immediateResponse,
        collect ? '우산 우산 사과 포도' : null,
      );
      expect(attempt.recallDetail?.delayedResponse, collect ? '사과 기차' : null);
      expect(
        jsonEncode(module.inputs.single.toMetadataJson()),
        isNot(contains('포도')),
      );
      controller.interrupt();
      expect(attempt.recallDetail, isNull);
      controller.dispose();
      module.pending.complete('old-job');
    });
  }

  test('skip and restart clear pending recall strings', () {
    final module = _Recorder();
    final controller = ScreeningController(
      module,
      plan: _plan,
      collectRecallDetail: true,
    )..start();
    _respond(controller, '우산');
    final skipped = controller.currentAttempt!;
    controller.skipCurrent(controller.currentStep!.stepId);
    expect(skipped.recallDetail, isNull);
    expect(module.inputs, isEmpty);

    controller.start();
    _respond(controller, '사과');
    controller.interrupt();
    controller.start();
    _respond(controller, '');
    _respond(controller, '');
    final attempt = module.inputs.single.attempts.single;
    expect(attempt.recallDetail?.immediateResponse, '');
    expect(attempt.recallDetail?.delayedResponse, '');
    expect(attempt.recallInput?.immediateCorrect, 0);
    expect(attempt.recallInput?.delayedCorrect, 0);
    controller.dispose();
    module.pending.complete('old-job');
  });

  for (final include in [false, true]) {
    test(
      'HTTP multipart keeps Q5 separate and releases detail after upload ($include)',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'http://synthetic/api/v1/'));
        final attempt =
            TaskAttempt(id: 'recall', type: _recall, protocolId: _protocol)
              ..status = InputStatus.completed
              ..recallInput = const RecallInput(2, 2)
              ..recallDetail = include
                  ? const RecallDetailInput('우산 사과 포도', '사과 기차')
                  : null;
        final uploads = <Map<String, dynamic>>[];
        final keys = <Object?>[];
        var analyses = 0;
        final adapter = FakeHttpAdapter((options, bytes) async {
          switch (options.path) {
            case 'health':
              return jsonReply({'status': 'ok', 'analysis_mode': 'mock'});
            case 'sessions':
              return jsonReply({
                'session_id': 'server',
                'client_session_id': 'client',
              }, 201);
            case 'sessions/server/attempts':
              return jsonReply({
                'session_id': 'server',
                'attempt_id': 'attempt',
                'client_attempt_id': 'recall',
              }, 201);
            case 'sessions/server/attempts/attempt/assets':
              final form = options.data as FormData;
              uploads.add(
                jsonDecode(form.fields.single.value) as Map<String, dynamic>,
              );
              keys.add(options.headers['Idempotency-Key']);
              if (uploads.length == 1) {
                throw DioException(
                  requestOptions: options,
                  type: DioExceptionType.receiveTimeout,
                );
              }
              return jsonReply({
                'session_id': 'server',
                'attempt_id': 'attempt',
                'asset_id': 'asset',
              }, 201);
            case 'sessions/server/analyze':
              if (++analyses == 1) {
                return jsonReply({
                  'error': {'code': 'TEMPORARY'},
                }, 500);
              }
              return jsonReply({
                'session_id': 'server',
                'analysis_id': 'analysis',
              }, 202);
            case 'sessions/server':
              return jsonReply({}, 204);
            default:
              throw StateError(options.path);
          }
        });
        dio.httpClientAdapter = adapter;
        final module = ApiScreeningModule(
          ApiClient('http://synthetic', dio: dio),
          uploadAllowed: true,
        );
        final input = SessionInput('client', [attempt]);
        await expectLater(module.submit(input), throwsA(isA<ApiFailure>()));
        expect(attempt.recallDetail, isNull);
        expect(await module.submit(input), 'analysis');
        expect(uploads, hasLength(2));
        expect(uploads.first, uploads.last);
        expect(keys.first, keys.last);
        expect(uploads.first['q5_input'], attempt.recallInput!.toJson());
        expect(
          uploads.first['recall_detail'],
          include
              ? {
                  'version': '1',
                  'immediate_response': '우산 사과 포도',
                  'delayed_response': '사과 기차',
                }
              : null,
        );
        await module.releaseSession('client');
        dio.close();
      },
    );
  }

  test(
    'Flutter gets the FakeProvider recall note over local HTTP',
    () async {
      HttpOverrides.global = null;
      final client = ApiClient(_previewUrl);
      final controller = ScreeningController(
        ApiScreeningModule(client, uploadAllowed: true),
        plan: _plan,
        collectRecallDetail: true,
      );
      try {
        controller.start();
        _respond(controller, '우산 사과 우산 포도');
        _respond(controller, '사과 기차');
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (controller.result?.guidelineStatus != 'succeeded' &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(controller.stage, SessionStage.result);
        final result = controller.result!;
        expect(result.guidelineStatus, 'succeeded');
        expect(result.guideline!['model'], 'local-fake-recall');
        expect(result.guideline!['result_revision'], result.resultRevision);
        final notes = result.guideline!['task_notes'] as List;
        final recall = notes.singleWhere(
          (note) => note['task_type'] == 'delayed_recall',
        );
        expect(
          recall['text'],
          '사과는 즉시 회상과 지연 회상에서 모두 기억했어요. 우산은 즉시 회상에서만, 기차는 지연 회상에서만 떠올렸어요.',
        );
        expect(recall['text'], isNot(contains('포도')));
        expect(controller.attempts.single.recallDetail, isNull);
      } finally {
        controller.dispose();
        await controller.cleanup;
        client.dio.close();
      }
    },
    skip: _previewUrl != 'http://127.0.0.1:8040'
        ? 'requires the local FakeProvider preview on port 8040'
        : false,
  );
}
