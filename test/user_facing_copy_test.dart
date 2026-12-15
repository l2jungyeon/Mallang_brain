import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_config.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/presentation/model_result_view.dart';

import 'text_finder.dart';

/// 2026-11-25: release 화면에는 유지보수용 문구(오류 코드·LLM 설정·모델 버전·dB)를
/// 보이지 않고, 쪽 넘김 화면은 쪽이 늘어나도 보던 쪽에 머문다.
Map<String, dynamic> _body(
  String guidelineStatus, {
  String prompt = 'mock_guideline_ko_v1',
}) {
  final body = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  body['result_revision'] = List.filled(64, 'a').join();
  body['guideline_status'] = guidelineStatus;
  if (guidelineStatus == 'failed') {
    body['guideline'] = null;
    body['guideline_error_code'] = 'LLM_TIMEOUT';
  } else {
    (body['guideline'] as Map<String, dynamic>).addAll({
      'provenance': 'llm',
      'provider': 'bedrock',
      'model': 'synthetic-model',
      'input_analysis_mode': 'mock',
      'analysis_id': body['analysis_id'],
      'result_revision': body['result_revision'],
      'prompt_version': prompt,
      'schema_version': '1.0',
      'task_notes': [],
    });
  }
  return body;
}

ScreeningResult _result(String guidelineStatus) =>
    ScreeningResult.fromJson(_body(guidelineStatus));

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('release screens hide maintenance-only text', (tester) async {
    final previous = showDevInfo;
    showDevInfo = false;
    addTearDown(() => showDevInfo = previous);

    await tester.pumpWidget(
      _host(GuidelineContent(result: _result('failed'), onRetry: () {})),
    );
    expect(
      findText('결과 설명을 만들지 못했어요.\n앞쪽의 검사별·영역별 결과는 그대로 볼 수 있어요.'),
      findsOneWidget,
    );
    expect(findText('설명 다시 만들기'), findsOneWidget);
    expect(findTextContaining('오류 코드'), findsNothing);
    expect(findTextContaining('LLM'), findsNothing);

    await tester.pumpWidget(
      _host(GuidelineContent(result: _result('succeeded'))),
    );
    expect(findText('AI가 쓴 설명이에요'), findsOneWidget);
    expect(findTextContaining('Bedrock'), findsNothing);

    await tester.pumpWidget(
      _host(
        const ModelTaskDetail(
          result: TaskResult(
            ScreeningTaskType.semanticFluency,
            'attempt',
            TaskStatus.succeeded,
            0.4,
            1,
            scoringSystem: 'p2_voice_rf_v1',
            modelVersion: 'p2_voice_synthetic',
            analysisMode: 'model',
            qualityFlags: ['trained_on_english_speakers'],
            metrics: {
              'timing_features': {
                'dur': 60,
                'speech_ratio': 0.7,
                'n_pause_long': 4,
              },
              'signal_check': {
                'dynamic_range_db': 30,
                'speech_level_dbfs': -20,
                'noise_floor_dbfs': -50,
              },
            },
          ),
        ),
      ),
    );
    expect(findTextContaining('말한 시간 70%'), findsNothing);
    // 결과가 나온 음성 검사는 한계 문구 목록을 숨긴다(2026-11-28).
    expect(
      findText('· ${qualityFlagNotes['trained_on_english_speakers']}'),
      findsNothing,
    );
    expect(findTextContaining('dBFS'), findsNothing);
    expect(findTextContaining('p2_voice_synthetic'), findsNothing);
    expect(findTextContaining('[개발]'), findsNothing);
  });

  testWidgets('debug builds keep maintenance details for developers', (
    tester,
  ) async {
    final previous = showDevInfo;
    showDevInfo = true;
    addTearDown(() => showDevInfo = previous);
    await tester.pumpWidget(_host(GuidelineContent(result: _result('failed'))));
    expect(findText('오류 코드: LLM_TIMEOUT'), findsOneWidget);
  });

  testWidgets('paged body stays on the page being read when pages are added', (
    tester,
  ) async {
    Widget pages(List<String> ids) => MaterialApp(
      home: Scaffold(
        body: PagedBody(
          pages: [for (final id in ids) Text('page $id', key: ValueKey(id))],
        ),
      ),
    );
    await tester.pumpWidget(pages(['a', 'b', 'c', 'd', 'e']));
    expect(findText('1 / 5쪽'), findsOneWidget);
    await tester.tap(findText('다음'));
    await tester.pump();
    await tester.tap(findText('다음'));
    await tester.pump();
    expect(findText('page c'), findsOneWidget);

    // 결과 설명이 늦게 도착해 앞에 쪽이 끼어들어도 보던 쪽(c)에 머문다.
    await tester.pumpWidget(pages(['a', 'b', 'x', 'y', 'c', 'd', 'e']));
    expect(findText('page c'), findsOneWidget);
    expect(findText('5 / 7쪽'), findsOneWidget);

    // 쪽이 적으면 숫자 없이 점만 보인다.
    await tester.pumpWidget(pages(['a', 'b']));
    expect(findTextContaining('쪽'), findsNothing);
  });

  test('the app accepts the prompt version the server currently sends', () {
    // 서버 프롬프트 버전을 올렸는데 앱이 받지 못하면 설명이 '작성 중'에 멈춘다.
    final source = File('backend/app/guidelines.py').readAsStringSync();
    final current = RegExp(
      r'^PROMPT_VERSION = "([^"]+)"',
      multiLine: true,
    ).firstMatch(source)!.group(1)!;
    final r = ScreeningResult.fromJson(_body('succeeded', prompt: current));
    expect(r.guidelineStatus, 'succeeded');
  });

  test('newer server prompt versions are accepted, unknown names are not', () {
    for (final v in [
      'result_guideline_ko_v4',
      'result_guideline_ko_v6',
      'result_guideline_ko_v10',
      'result_guideline_ko_v11',
      'result_guideline_ko_v123',
    ]) {
      final r = ScreeningResult.fromJson(_body('succeeded', prompt: v));
      expect(r.guidelineStatus, 'succeeded');
    }
    for (final v in [
      'other_v1',
      'result_guideline_ko_v1',
      'result_guideline_ko_v0',
      'result_guideline_ko_v01',
    ]) {
      expect(
        () => ScreeningResult.fromJson(_body('succeeded', prompt: v)),
        throwsFormatException,
      );
    }
  });
}
