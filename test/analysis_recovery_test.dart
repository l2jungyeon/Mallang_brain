import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/screening/data/analysis_failure_mapper.dart';
import 'package:mallang_brain/features/screening/domain/analysis_failure.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'http_test_support.dart';
import 'http_test.dart' show clientWith;
import 'screening_test.dart' show ControlledModule, finish, flush;

ScreeningResult resultFixture({bool failed = false}) {
  final json = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  if (failed) json['status'] = 'failed';
  return ScreeningResult.fromJson(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async => png = await samplePng());

  ScreeningController controller(ControlledModule module) {
    final c = ScreeningController(
      module,
      audioFactory: fakeAudioController,
      cdtExporter: FakeCdtExporter(png),
    )..start();
    addTearDown(() async {
      c.dispose();
      await c.cleanup;
    });
    return c;
  }

  test(
    'transport and unstructured HTTP failures preserve distinct recovery facts',
    () async {
      for (final status in [404, 422, 503, 504]) {
        final adapter = FakeHttpAdapter(
          (options, bytes) async => ResponseBody.fromString(
            'synthetic private upstream body',
            status,
          ),
        );
        final client = clientWith(adapter);
        try {
          await client.get('analyses/synthetic');
          fail('HTTP failure expected');
        } on ApiFailure catch (error) {
          expect(error.code, 'HTTP_ERROR');
          expect(error.statusCode, status);
          expect(error.retryable, isFalse);
          expect(mapAnalysisFailure(error), switch (status) {
            404 => AnalysisFailure.sessionExpired,
            422 => AnalysisFailure.invalidInput,
            503 => AnalysisFailure.serverUnavailable,
            _ => AnalysisFailure.timeout,
          });
          expect(error.toString(), isNot(contains('private')));
        } finally {
          client.dio.close();
        }
      }
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final adapter = FakeHttpAdapter(
          (options, bytes) async =>
              throw DioException(requestOptions: options, type: type),
        );
        final client = clientWith(adapter);
        try {
          await client.get('health');
          fail('Transport failure expected');
        } on ApiFailure catch (error) {
          expect(error.statusCode, isNull);
          expect(error.retryable, isTrue);
          expect(
            mapAnalysisFailure(error),
            type == DioExceptionType.connectionError
                ? AnalysisFailure.connection
                : AnalysisFailure.timeout,
          );
        } finally {
          client.dio.close();
        }
      }
    },
  );

  test('structured identity/input failures cannot be retried even if marked transient', () {
    for (final code in [
      'SESSION_NOT_FOUND',
      'ANALYSIS_NOT_FOUND',
      'ATTEMPT_NOT_FOUND',
      'INPUT_FILE_UNAVAILABLE',
      'INPUT_ASSET_MISMATCH',
      'IDEMPOTENCY_CONFLICT',
      'SESSION_INPUT_CHANGED',
      'INVALID_RESPONSE',
      'RESPONSE_IDENTITY_MISMATCH',
      'UPLOAD_CONSENT_REQUIRED',
      'UNSUPPORTED_SERVER',
    ]) {
      final error = ApiFailure(code, retryable: true, statusCode: 503);
      expect(mapAnalysisFailure(error).canRetry, isFalse, reason: code);
    }
    expect(
      mapAnalysisFailure(const ApiFailure('DEMO_TRANSIENT_FAILURE')).canRetry,
      isTrue,
    );
    for (final status in [404, 409, 422]) {
      expect(
        mapAnalysisFailure(
          ApiFailure('DEMO_TRANSIENT_FAILURE', statusCode: status),
        ).canRetry,
        isFalse,
      );
    }
    expect(
      mapAnalysisFailure(TimeoutException('synthetic private text')),
      AnalysisFailure.timeout,
    );
    expect(
      mapAnalysisFailure(const FormatException('synthetic private text')),
      AnalysisFailure.invalidResponse,
    );
    expect(
      mapAnalysisFailure(StateError('synthetic private text')),
      AnalysisFailure.unknown,
    );
  });

  test('connection failure retries the same job once per tap and clears its failure', () async {
    final module = ControlledModule();
    final c = controller(module);
    await finish(c);
    await flush();
    final id = c.analysisId;
    final attempts = c.attempts.map((a) => a.id).toList();
    module.responses.last.completeError(
      const ApiFailure('NETWORK_ERROR', retryable: true),
    );
    await flush();
    expect(c.analysisFailure, AnalysisFailure.connection);
    expect(c.canRetryAnalysis, isTrue);
    final retry = c.retry();
    await c.retry();
    expect(c.stage, SessionStage.processing);
    expect(c.analysisFailure, isNull);
    expect(module.responses.length, 2);
    module.responses.last.complete(resultFixture());
    await retry;
    expect(c.stage, SessionStage.result);
    expect(c.analysisId, id);
    expect(c.attempts.map((a) => a.id), attempts);
    expect(module.submits, 1);
    expect(c.canRetryAnalysis, isFalse);
  });

  test(
    'submit failure retries with the same session and completed input',
    () async {
      final module = ControlledModule()..delayedSubmit = Completer<String>();
      final c = controller(module);
      await finish(c);
      final sid = c.sessionId;
      final attempts = c.attempts.map((a) => a.id).toList();
      module.delayedSubmit!.completeError(
        const ApiFailure('NETWORK_TIMEOUT', retryable: true),
      );
      await flush();
      expect(c.analysisId, isNull);
      expect(c.analysisFailure, AnalysisFailure.timeout);
      module.delayedSubmit = null;
      final retry = c.retry();
      await flush();
      module.responses.last.complete(resultFixture());
      await retry;
      expect(c.sessionId, sid);
      expect(c.attempts.map((a) => a.id), attempts);
      expect(module.submits, 2);
      expect(c.stage, SessionStage.result);
    },
  );

  test(
    'expired session refuses retry and new test resets failure and identifiers',
    () async {
      final module = ControlledModule();
      final c = controller(module);
      await finish(c);
      await flush();
      final sid = c.sessionId;
      module.responses.last.completeError(
        const ApiFailure('ANALYSIS_NOT_FOUND', statusCode: 404),
      );
      await flush();
      expect(c.analysisFailure, AnalysisFailure.sessionExpired);
      expect(c.canRetryAnalysis, isFalse);
      await c.retry();
      expect(module.submits, 1);
      expect(module.responses.length, 1);
      c.start();
      expect(c.sessionId, isNot(sid));
      expect(c.analysisId, isNull);
      expect(c.analysisFailure, isNull);
      expect(c.stage, SessionStage.collecting);
    },
  );

  test(
    'terminal analysis failure is restart-only and never becomes a result',
    () async {
      final module = ControlledModule();
      final c = controller(module);
      await finish(c);
      await flush();
      module.responses.last.complete(resultFixture(failed: true));
      await flush();
      expect(c.analysisFailure, AnalysisFailure.analysisFailed);
      expect(c.stage, SessionStage.error);
      expect(c.result, isNull);
      await c.retry();
      expect(module.responses.length, 1);
    },
  );

  test(
    'invalid input and mismatched result cannot be resubmitted by retry',
    () async {
      for (final code in ['INPUT_FILE_CHANGED', 'RESPONSE_IDENTITY_MISMATCH']) {
        final module = ControlledModule();
        final c = controller(module);
        await finish(c);
        await flush();
        module.responses.last.completeError(ApiFailure(code));
        await flush();
        expect(c.canRetryAnalysis, isFalse);
        expect(c.result, isNull);
        await c.retry();
        expect(module.submits, 1);
        expect(module.responses.length, 1);
      }
    },
  );

  test(
    'late error after cancellation cannot mark a new session as failed',
    () async {
      final module = ControlledModule();
      final c = controller(module);
      await finish(c);
      await flush();
      final response = module.responses.last;
      c.interrupt();
      c.start();
      response.completeError(const ApiFailure('SESSION_NOT_FOUND'));
      await flush();
      expect(c.analysisFailure, isNull);
      expect(c.stage, SessionStage.collecting);
      expect(c.result, isNull);
    },
  );
}
