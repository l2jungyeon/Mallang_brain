import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_config.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/screening/data/api_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'http_test_support.dart';
import 'text_finder.dart';

ApiClient clientWith(FakeHttpAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'http://synthetic/api/v1/'));
  dio.httpClientAdapter = adapter;
  return ApiClient('http://synthetic', dio: dio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async {
    png = await samplePng();
  });

  test(
    'explicit transport config rejects unknown mode, credentials and URL path',
    () {
      expect(
        AppConfig.fromValues('http', 'http://10.0.2.2:8000').usesHttp,
        isTrue,
      );
      for (final (mode, url) in [
        ('real', 'http://localhost'),
        ('http', 'http://user:secret@localhost'),
        ('http', 'ftp://localhost'),
        ('http', 'http://localhost/api/v1'),
      ]) {
        expect(() => AppConfig.fromValues(mode, url), throwsFormatException);
      }
    },
  );

  test('upload consent blocks file/network work', () async {
    final fixture = await SyntheticHttpInput.create(png);
    final adapter = FakeHttpAdapter((options, bytes) async => jsonReply({}));
    final client = clientWith(adapter);
    final module = ApiScreeningModule(client, uploadAllowed: false);
    await expectLater(
      module.submit(fixture.input),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.code,
          'code',
          'UPLOAD_CONSENT_REQUIRED',
        ),
      ),
    );
    expect(adapter.requests, isEmpty);
    await fixture.dispose();
    client.dio.close();
  });

  test(
    'response timeout reuses idempotency key and reconstructs multipart body',
    () async {
      final bodies = <Uint8List>[];
      final keys = <Object?>[];
      final adapter = FakeHttpAdapter((options, bytes) async {
        bodies.add(bytes);
        keys.add(options.headers['Idempotency-Key']);
        if (bodies.length == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          );
        }
        return jsonReply({'asset_id': 'same_asset'}, 201);
      });
      final client = clientWith(adapter);
      final result = await client.create(
        'assets',
        'same_key',
        () => FormData.fromMap({
          'metadata': 'synthetic',
          'audio': MultipartFile.fromBytes([
            1,
            2,
            3,
          ], filename: 'synthetic.wav'),
        }),
        CancelToken(),
      );
      expect(result['asset_id'], 'same_asset');
      expect(keys, ['same_key', 'same_key']);
      expect(
        bodies.every(
          (b) => utf8.decode(b, allowMalformed: true).contains('synthetic.wav'),
        ),
        isTrue,
      );
      client.dio.close();
    },
  );

  test(
    'HTTP failure is preserved without local program or analysis fallback',
    () async {
      final adapter = FakeHttpAdapter(
        (options, bytes) async => jsonReply({
          'error': {'code': 'DEMO_TRANSIENT_FAILURE'},
        }, 503),
      );
      final client = clientWith(adapter);
      await expectLater(
        ApiProgramRepository(client).load(),
        throwsA(isA<ApiFailure>()),
      );
      final fixture = await SyntheticHttpInput.create(png);
      final module = ApiScreeningModule(client, uploadAllowed: true);
      await expectLater(
        module.submit(fixture.input),
        throwsA(isA<ApiFailure>()),
      );
      expect(adapter.requests.every((r) => r.method == 'GET'), isTrue);
      await module.releaseSession(fixture.input.sessionId);
      await fixture.dispose();
      client.dio.close();
    },
  );

  test('cancel during late session creation settles upload lease and ignores response', () async {
    final pending = Completer<ResponseBody>();
    final created = Completer<void>();
    final adapter = FakeHttpAdapter((options, bytes) async {
      if (options.method == 'GET') {
        return jsonReply({'status': 'ok', 'analysis_mode': 'mock'});
      }
      created.complete();
      return pending.future;
    });
    final client = clientWith(adapter);
    final fixture = await SyntheticHttpInput.create(png);
    final module = ApiScreeningModule(client, uploadAllowed: true);
    final work = module.submit(fixture.input);
    final error = expectLater(work, throwsA(isA<ApiFailure>()));
    await created.future;
    final altered = SessionInput(
      fixture.input.sessionId,
      fixture.input.attempts,
      protocolId: 'different_plan',
    );
    await expectLater(
      module.submit(altered),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.code,
          'code',
          'SESSION_INPUT_CHANGED',
        ),
      ),
    );
    await module.releaseSession(fixture.input.sessionId);
    pending.complete(
      jsonReply({
        'session_id': 'late_session',
        'client_session_id': fixture.input.sessionId,
      }, 201),
    );
    await error;
    expect(
      adapter.requests.where((r) => r.path.contains('/attempts')),
      isEmpty,
    );
    await fixture.dispose();
    client.dio.close();
  });

  test(
    'result parser preserves model/mapping versions and recommendations',
    () {
      final json = jsonDecode(
        File('assets/mock/screening_completed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final result = ScreeningResult.fromJson(json);
      expect(result.tasks.first.modelVersion, 'mock_v1');
      expect(result.tasks.first.scoringSystem, 'demo_only');
      expect(result.domains.first.mappingVersion, 'demo_v1');
      expect(result.domains.first.limitations, isNotEmpty);
      expect(result.recommendations.single.programId, 'demo_shape_match_01');
      (json['guideline'] as Map)['next_steps'] = [123];
      expect(() => ScreeningResult.fromJson(json), throwsFormatException);
    },
  );

  test('session file cleanup waits for the module upload lease', () async {
    final module = LeasedModule();
    final collectors = <AudioCaptureController>[];
    final controller = ScreeningController(
      module,
      cdtExporter: FakeCdtExporter(png),
      audioFactory: (context) {
        final collector = fakeAudioController(context);
        collectors.add(collector);
        return collector;
      },
    );
    controller.start();
    await completeClock(controller);
    await completeAudio(controller);
    final owned = controller.attempts
        .firstWhere((a) => a.audioInput != null)
        .audioInput!;
    controller.interrupt();
    await Future<void>.delayed(Duration.zero);
    expect(module.released, isTrue);
    final submittedFiles = collectors.first.files as FakeAudioFiles;
    expect(submittedFiles.files.containsKey(owned.path), isTrue);
    expect(module.done.isCompleted, isFalse);
    module.done.complete();
    await controller.cleanup;
    expect(submittedFiles.deleted, contains(owned.path));
    expect(submittedFiles.files, isEmpty);
    controller.dispose();
  });

  testWidgets('HTTP start requires explicit consent and shows its transport', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter((options, bytes) async => jsonReply([]));
    final client = clientWith(adapter);
    await tester.pumpWidget(
      MallangApp(
        config: const AppConfig(transport: AnalysisTransport.http),
        apiClient: client,
        cdtExporter: FakeCdtExporter(png),
        audioFactory: fakeAudioController,
      ),
    );
    await tester.ensureVisible(findText('검사 시작'));
    await tester.tap(findText('검사 시작'));
    await tester.pumpAndSettle();
    await revealText(tester, '검사 시작하기');
    final start = find.widgetWithText(FilledButton, '검사 시작하기');
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    expect(adapter.requests, isEmpty);
    final checkbox = find.byType(CheckboxListTile);
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(findText('다 외웠어요'), findsOneWidget);
    expect(findText('개발용 시나리오 선택'), findsNothing);
    // After consent only the picture-stimulus GET may run: no user input sent.
    expect(
      adapter.requests.map((r) => '${r.method} ${r.path} ${r.data}'),
      everyElement('GET stimuli/cookie_theft_bdae_v1 null'),
    );
    await tester.pumpWidget(const SizedBox());
    client.dio.close();
  });
}

class LeasedModule implements ScreeningModule, SessionRequestLifecycle {
  final done = Completer<void>();
  bool released = false;
  @override
  Future<void> releaseSession(String id) {
    released = true;
    return done.future;
  }

  @override
  Future<String> submit(SessionInput input) async => 'unused';
  @override
  Future<ScreeningResult> getStatus(String id) => throw UnimplementedError();
  @override
  Future<void> cancel(String id) async {}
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
