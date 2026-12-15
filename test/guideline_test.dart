import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'text_finder.dart';

Map<String, dynamic> _json(String status) {
  final body = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  body['result_revision'] = List.filled(64, 'a').join();
  body['guideline_status'] = status;
  if (status != 'succeeded') {
    body['guideline'] = null;
    body['guideline_error_code'] = status == 'failed' ? 'LLM_TIMEOUT' : null;
  } else {
    final g = body['guideline'] as Map<String, dynamic>;
    g.addAll({
      'provenance': 'llm',
      'provider': 'bedrock',
      'model': 'synthetic-model',
      'input_analysis_mode': 'mock',
      'analysis_id': body['analysis_id'],
      'result_revision': body['result_revision'],
      'prompt_version': 'mock_guideline_ko_v1',
      'schema_version': '1.0',
      'task_notes': [
        {'task_type': 'trail_making_b', 'text': '미평가 검사입니다.'},
      ],
    });
  }
  return body;
}

class _Module implements ScreeningModule, GuidelineRetryModule {
  int submits = 0, polls = 0, retries = 0;
  Completer<ScreeningResult> next = Completer();
  @override
  bool get supportsGuidelineRetry => true;
  @override
  Future<String> submit(SessionInput input) async {
    submits++;
    return 'demo_analysis_001';
  }

  @override
  Future<ScreeningResult> getStatus(String id) async {
    polls++;
    return polls == 1
        ? ScreeningResult.fromJson(_json('pending'))
        : next.future;
  }

  @override
  Future<void> retryGuideline(String id) async {
    retries++;
  }

  @override
  Future<void> cancel(String id) async {}
}

Future<void> _collect(ScreeningController c) async {
  c.start();
  await completeClock(c);
  await completeAudio(c);
  await completeAudio(c);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async {
    png = await samplePng();
  });

  test('LLM provenance preserves Mock screening; mismatched result reference rejected', () {
    final body = _json('succeeded');
    final result = ScreeningResult.fromJson(body);
    expect(result.guideline!['provenance'], 'llm');
    expect(result.tasks.every((t) => t.rawScore == null), isTrue);
    (body['guideline'] as Map)['analysis_id'] = 'another_result';
    expect(() => ScreeningResult.fromJson(body), throwsFormatException);
  });

  test('terminal results remain visible during generation, failure and guideline-only retry', () async {
    final module = _Module();
    final c = ScreeningController(
      module,
      cdtExporter: FakeCdtExporter(png),
      audioFactory: fakeAudioController,
    );
    await _collect(c);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.stage, SessionStage.result);
    expect(c.result!.guidelineStatus, 'pending');
    expect(c.guidelineLoading, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    module.next.complete(ScreeningResult.fromJson(_json('failed')));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.stage, SessionStage.result);
    expect(c.result!.tasks.length, 3);
    expect(c.result!.guidelineStatus, 'failed');
    expect(c.guidelineLoading, isFalse);
    module.next = Completer();
    final work = c.retryGuideline();
    unawaited(c.retryGuideline());
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    module.next.complete(ScreeningResult.fromJson(_json('succeeded')));
    await work;
    expect(c.result!.guideline!['provenance'], 'llm');
    expect(module.submits, 1);
    expect(module.retries, 1);
    c.dispose();
    await c.cleanup;
  });

  test('late guideline response cannot populate a new session', () async {
    final module = _Module();
    final c = ScreeningController(
      module,
      cdtExporter: FakeCdtExporter(png),
      audioFactory: fakeAudioController,
    );
    await _collect(c);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    c.start();
    module.next.complete(ScreeningResult.fromJson(_json('succeeded')));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.result, isNull);
    expect(c.stage, SessionStage.collecting);
    expect(c.guidelineLoading, isFalse);
    c.dispose();
    await c.cleanup;
  });

  testWidgets(
    'unified guideline UI distinguishes generated, pending and failure',
    (tester) async {
      Widget page(String state) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GuidelineContent(
              result: ScreeningResult.fromJson(_json(state)),
              onRetry: () {},
            ),
          ),
        ),
      );
      await tester.pumpWidget(page('pending'));
      expect(findText('말랑이가 설명을 쓰고 있어요…'), findsOneWidget);
      await tester.pumpWidget(page('succeeded'));
      expect(
        findText('Claude(AWS Bedrock) 생성 가이드라인 · 입력은 Mock 데모 결과'),
        findsOneWidget,
      );
      expect(findText('선 잇기 · 미평가 검사입니다.'), findsOneWidget);
      await tester.pumpWidget(page('failed'));
      expect(findText('오류 코드: LLM_TIMEOUT'), findsOneWidget);
      expect(findText('가이드라인 생성 제한 시간을 초과했습니다.'), findsOneWidget);
      expect(findText('설명 다시 만들기'), findsOneWidget);
      expect(
        findText('[개발] LLM 연결 또는 응답 검증에 실패했습니다. 검사 분석 실패와는 별개입니다.'),
        findsOneWidget,
      );
      final untrusted = _json('failed')
        ..['guideline_error_code'] = 'untrusted provider text';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GuidelineContent(result: ScreeningResult.fromJson(untrusted)),
          ),
        ),
      );
      expect(findText('오류 코드: LLM_UNKNOWN_ERROR'), findsOneWidget);
      expect(findTextContaining('untrusted provider text'), findsNothing);
    },
  );
}
