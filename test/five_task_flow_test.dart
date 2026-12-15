import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_config.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'widget_test.dart' as flow;
import 'text_finder.dart';

void main() {
  setUpAll(() async => flow.cdtPng = await samplePng());

  test('release build must name its mode and server', () {
    const url = 'http://10.0.2.2:8000';
    expect(
      () =>
          AppConfig.fromValues('mock', url, release: true, modeDefined: false),
      throwsFormatException,
      reason: 'no silent Mock in a release APK',
    );
    expect(
      () => AppConfig.fromValues(
        'http',
        url,
        release: true,
        baseUrlDefined: false,
      ),
      throwsFormatException,
      reason: 'no emulator default address in a release APK',
    );
    expect(AppConfig.fromValues('mock', url, release: true).usesHttp, isFalse);
    expect(
      AppConfig.fromValues(
        'http',
        'https://example.org',
        release: true,
      ).apiBaseUrl,
      'https://example.org',
    );
    // Debug builds keep the defaults for local development.
    expect(
      AppConfig.fromValues(
        'mock',
        url,
        modeDefined: false,
        baseUrlDefined: false,
      ).usesHttp,
      isFalse,
    );
  });

  testWidgets(
    'measured TMT and recall notes share the page and skips stay hidden',
    (tester) async {
      const tmt = '선을 잇는 데 55초가 걸렸어요. 순서 실수는 3번, 잇지 못한 동그라미는 0개예요.';
      const recall =
          '사과는 즉시 회상과 지연 회상에서 모두 기억했어요. 우산은 즉시 회상에서만, 기차는 지연 회상에서만 떠올렸어요.';
      const skippedNote = '미평가 검사입니다.';
      final result = localNotEvaluatedResult(
        analysisId: 'test',
        sessionId: 'test',
        protocolId: 'test',
        tasks: [
          TaskResult(
            ScreeningTaskType.clockDrawing,
            null,
            TaskStatus.skipped,
            null,
            null,
          ),
        ],
      );
      final withGuideline = ScreeningResult(
        analysisId: result.analysisId,
        status: result.status,
        tasks: result.tasks,
        domains: result.domains,
        guidelineStatus: 'succeeded',
        guideline: {
          ...result.guideline!,
          'task_notes': [
            {'task_type': 'clock_drawing', 'text': skippedNote},
            {'task_type': 'trail_making_b', 'text': tmt},
            {'task_type': 'delayed_recall', 'text': recall},
          ],
        },
      );
      final page = guidelinePages(withGuideline, didTmt: true, didRecall: true)
          .whereType<SectionCard>()
          .singleWhere((card) => card.title == '말랑이의 결과 설명');
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      expect(findText(tmt), findsOneWidget);
      expect(findText(recall), findsOneWidget);
      expect(findText('단어 회상'), findsOneWidget);
      expect(findText(skippedNote), findsNothing);
    },
  );

  testWidgets('default app runs all six steps to a result', (tester) async {
    await tester.pumpWidget(
      MallangApp(
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(flow.cdtPng),
      ),
    );
    await flow.tapText(tester, '검사 시작');
    await flow.revealText(tester, '6단계로 진행해요');
    expect(findText('6단계로 진행해요'), findsOneWidget);
    expect(findText('단어 회상'), findsOneWidget);
    // Not flow.tapText: it auto-answers the learning step.
    await flow.revealText(tester, '검사 시작하기');
    await tester.ensureVisible(findText('검사 시작하기'));
    await tester.tap(findText('검사 시작하기'));
    await tester.pumpAndSettle();

    await flow.tapText(tester, '다 외웠어요');
    await tester.enterText(find.byType(TextField), '우산 사과');
    await tester.pump();
    await flow.tapText(tester, '다 적었어요');

    await flow.revealText(tester, '2 / 6 단계');
    expect(findText('2 / 6 단계'), findsOneWidget);
    await flow.drawOnCanvas(tester);
    await flow.tapText(tester, '그림 제출');
    await flow.recordAndSubmit(tester);
    await flow.recordAndSubmit(tester);

    await flow.revealText(tester, '5 / 6 단계');
    expect(findText('5 / 6 단계'), findsOneWidget);
    // The TMT board ticks every second: pump, never pumpAndSettle here.
    await tester.ensureVisible(findText('선 잇기 시작'));
    await tester.tap(findText('선 잇기 시작'));
    await tester.pump();
    for (final label in demoTmtLabels) {
      final target = find.widgetWithText(OutlinedButton, label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await flow.revealText(tester, '6 / 6 단계');
    expect(findText('6 / 6 단계'), findsOneWidget);
    expect(findText('단어 회상'), findsWidgets);
    expect(findText('지연 회상'), findsNothing);
    await tester.enterText(find.byType(TextField), '우산');
    await tester.pump();
    await flow.tapText(tester, '다 적었어요');
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    await flow.revealText(tester, '검사 결과');
    expect(findText('검사 결과'), findsWidgets);
    await flow.revealText(tester, '선 잇기와 단어 회상 결과');
    expect(findText('선 잇기와 단어 회상 결과'), findsOneWidget);
    expect(findText('선별을 위한 참고 정보예요.\n의료적 진단을 대신하지 않아요.'), findsOneWidget);
    // Local Mock never invents a Q5 judgement.
    await flow.revealText(tester, '미평가 · 통합 분석 결과가 없어요.');
    expect(findText('미평가 · 통합 분석 결과가 없어요.'), findsOneWidget);
    await flow.revealText(tester, '데모 결과 · 실제 분석 아님');
    expect(findText('데모 결과 · 실제 분석 아님'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
