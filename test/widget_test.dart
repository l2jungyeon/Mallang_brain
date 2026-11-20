import 'audio_test_support.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:io';
import 'dart:convert';

import 'package:mallang_brain/features/screening/presentation/audio_input_view.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';

import 'cdt_test_support.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/data/placeholder_screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_input_view.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';

late Uint8List cdtPng;

Future<void> drawOnCanvas(WidgetTester tester) async {
  final canvas = find.byKey(const Key('cdt_canvas'));
  await tester.ensureVisible(canvas);
  final rect = tester.getRect(canvas);
  final gesture = await tester.startGesture(
    rect.topLeft + Offset(rect.width * .2, rect.height * .3),
  );
  await gesture.moveTo(
    rect.topLeft + Offset(rect.width * .7, rect.height * .6),
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

class FixtureBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();
  @override
  Future<ByteData> load(String key) async => throw UnimplementedError();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  if (text == '데모 검사 시작' && find.text('학습 단계 확인').evaluate().isNotEmpty) {
    await tapText(tester, '학습 단계 확인');
  }
}

Future<void> recordAndSubmit(WidgetTester tester) async {
  await tapText(tester, '녹음 시작');
  final audio = tester
      .widget<AudioInputView>(find.byType(AudioInputView))
      .controller;
  if (audio.context.protocol.fixedDuration) {
    // Fluency can be stopped early (scored as insufficient_data on the
    // server); here the full 60 s limit ends the recording.
    const early = '녹음 정지 (60초 전이면 평가 불가)';
    expect(find.text(early), findsOneWidget);
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text(early),
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          )
          .onPressed,
      isNotNull,
    );
    (audio.context.clock as FakeAudioClock).now += 61000;
    audio.tick();
    await tester.pumpAndSettle();
  } else {
    await tapText(tester, '녹음 정지');
  }
  await tapText(tester, '녹음 확인');
  await tapText(tester, '녹음 제출');
}

Future<void> completeFlow(
  WidgetTester tester, {
  String? scenario,
  ScreeningModule? module,
}) async {
  await tester.pumpWidget(
    MallangApp(
      audioFactory: fakeAudioController,
      assets: FixtureBundle(),
      cdtExporter: FakeCdtExporter(cdtPng),
      moduleFactory: (s) =>
          module ??
          MockScreeningModule(
            scenario: scenario == null
                ? s
                : scenario.startsWith('오류')
                ? MockScenario.error
                : MockScenario.partial,
            delay: Duration.zero,
            bundle: FixtureBundle(),
          ),
    ),
  );
  await tapText(tester, '검사 시작');
  await tapText(tester, '데모 검사 시작');
  expect(find.text('시계 그리기 (CDT)'), findsOneWidget);
  await drawOnCanvas(tester);
  await tapText(tester, '그림 제출');
  expect(find.text('그림 설명'), findsOneWidget);
  await recordAndSubmit(tester);
  expect(find.text('의미 유창성 (SFT)'), findsOneWidget);
  await recordAndSubmit(tester);
}

class ExpandedResultModule implements ScreeningModule {
  @override
  Future<String> submit(SessionInput input) async => 'expanded_fixture';
  @override
  Future<void> cancel(String id) async {}
  @override
  Future<ScreeningResult> getStatus(String id) async {
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    return ScreeningResult.fromJson(
      json,
      expectedTasks: ScreeningTaskType.values,
    );
  }
}

/// Server result where the speech analyzer (REAL_ANALYZERS=speech) filled rows.
class MixedResultModule extends ExpandedResultModule {
  @override
  Future<ScreeningResult> getStatus(String id) async {
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    json['analysis_mode'] = 'mixed';
    for (final row in json['task_results'] as List) {
      if (row['task_type'] == 'semantic_fluency') {
        row.addAll({
          'analysis_mode': 'model',
          'status': 'succeeded',
          'scoring_system': 'p2_voice_p_mci_or_dementia_0_1',
          'raw_score': 0.4250,
          'max_score': 1,
          'model_version': 'p2_voice_timing_v1',
          'metrics': {
            'model_task': 'SFT',
            'timing_features': {
              'dur': 60.0,
              'speech_ratio': 0.4258,
              'n_pause_long': 24,
            },
          },
          'quality_flags': ['threshold_not_calibrated_for_korean'],
        });
      }
      if (row['task_type'] == 'picture_description') {
        row.addAll({
          'analysis_mode': 'model',
          'status': 'insufficient_data',
          'scoring_system': 'p2_voice_p_mci_or_dementia_0_1',
          'raw_score': null,
          'max_score': 1,
          'model_version': 'p2_voice_timing_v1',
          'metrics': <String, dynamic>{},
          'quality_flags': ['near_silent_recording'],
        });
      }
    }
    return ScreeningResult.fromJson(json);
  }
}

/// Server that provides the training picture (served from outside the repo).
class StimulusMockModule extends MockScreeningModule
    implements PictureStimulusSource {
  StimulusMockModule() : super(delay: Duration.zero, bundle: FixtureBundle());
  SessionInput? submitted;
  @override
  Future<PictureStimulus?> loadPictureStimulus() async =>
      PictureStimulus(cookieTheftStimulusId, cdtPng, cookieTheftCredit);
  @override
  Future<String> submit(SessionInput input) {
    submitted = input;
    return super.submit(input);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('server picture replaces the built-in scene and is recorded', (
    tester,
  ) async {
    final module = StimulusMockModule();
    await completeFlow(tester, module: module);
    final picture = module.submitted!.attempts
        .singleWhere((a) => a.type == ScreeningTaskType.pictureDescription)
        .audioInput!;
    expect(picture.protocol.stimulusId, cookieTheftStimulusId);
    expect(picture.toJson()['stimulus_id'], cookieTheftStimulusId);
  });
  test('placeholder wrapper forwards the server picture', () async {
    final wrapped = PlaceholderScreeningModule(StimulusMockModule());
    expect((await wrapped.loadPictureStimulus())?.id, cookieTheftStimulusId);
    final plain = PlaceholderScreeningModule(
      MockScreeningModule(delay: Duration.zero),
    );
    expect(await plain.loadPictureStimulus(), isNull);
  });
  testWidgets('built-in park scene stays when no server picture', (
    tester,
  ) async {
    await completeFlow(tester);
    // Default mock module has no picture source: nothing about Cookie Theft.
    expect(find.textContaining('Cookie Theft'), findsNothing);
  });
  test('mixed snapshot parses model rows; unknown modes are rejected', () {
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(ScreeningResult.fromJson(json).hasModelResults, isFalse);
    json['analysis_mode'] = 'real';
    expect(() => ScreeningResult.fromJson(json), throwsFormatException);
    expect(fluencyAudioProtocol.maximumMs, 60000);
  });
  testWidgets('model rows show score, timing and limits on the result screen', (
    tester,
  ) async {
    await completeFlow(tester, module: MixedResultModule());
    expect(find.text('실제 모델 분석 포함 · 진단 아님'), findsOneWidget);
    expect(find.text('데모 결과 · 실제 분석 아님'), findsNothing);
    expect(find.text('의미 유창성 (SFT) · 모델 분석 완료'), findsOneWidget);
    expect(find.text('말하기 패턴 지수 0.42 (0–1)'), findsOneWidget);
    expect(find.text('녹음 60초 · 말한 시간 43% · 0.5초 이상 쉼 24회'), findsOneWidget);
    expect(find.text('그림 설명 · 평가 불가 · 데이터 부족'), findsOneWidget);
    expect(find.text('· 녹음이 거의 무음입니다 · 마이크를 확인해주세요'), findsOneWidget);
    expect(find.text('시계 그리기 (CDT) · 데모 분석 완료'), findsOneWidget);
  });
  setUpAll(() async {
    cdtPng = await samplePng();
  });
  testWidgets('result list renders expanded missing tasks as unassessed', (
    tester,
  ) async {
    await completeFlow(tester, module: ExpandedResultModule());
    expect(find.text('선 잇기 (TMT-B) · 미평가 · 결과 없음'), findsOneWidget);
    expect(find.text('지연 회상 · 미평가 · 결과 없음'), findsOneWidget);
    expect(find.text('데모 결과 · 실제 분석 아님'), findsOneWidget);
  });
  testWidgets('three tasks, results, guidelines, programs and fresh start', (
    tester,
  ) async {
    await completeFlow(tester);
    expect(find.text('데모 결과 · 실제 분석 아님'), findsOneWidget);
    expect(find.text('일화 기억 (지연 회상) · 미평가'), findsOneWidget);
    expect(find.text('처리속도 · 미평가'), findsOneWidget);
    expect(find.text('주의 · 미평가'), findsOneWidget);
    expect(find.text('가이드라인'), findsOneWidget);
    expect(find.text('가이드라인 보기'), findsNothing);
    await tapText(tester, '인지 건강 프로그램 시작!');
    expect(find.text('시작!'), findsOneWidget);
    expect(find.text('인지 프로그램 목록'), findsNothing);
    await tapText(tester, '돌아가기');
    await tapText(tester, '홈으로');
    await tapText(tester, '검사 시작');
    await tapText(tester, '데모 검사 시작');
    expect(find.text('1 / 3 · Demo protocol'), findsOneWidget);
  });
  testWidgets('error fixture retry preserves flow', (tester) async {
    await completeFlow(tester, scenario: '오류 데모 (첫 조회 실패 → 재시도 성공)');
    expect(find.text('분석 재시도'), findsOneWidget);
    await tapText(tester, '분석 재시도');
    expect(find.text('데모 결과 안내'), findsOneWidget);
  });
  testWidgets('partial result and guideline failure stay distinct', (
    tester,
  ) async {
    await completeFlow(tester, scenario: '부분 결과 데모');
    expect(find.text('일부 결과만 제공됩니다'), findsOneWidget);
    expect(find.text('의미 유창성 (SFT) · 평가 불가 · 데이터 부족'), findsOneWidget);
    await tapText(tester, '부분 결과 다시 확인');
    expect(find.text('일부 결과만 제공됩니다'), findsOneWidget);
    expect(
      find.text('예시 가이드라인을 불러오지 못했습니다. 검사별 상태와 영역별 결과는 유지됩니다.'),
      findsOneWidget,
    );
  });
  testWidgets('double tap cannot skip tasks, back allows keep or stop', (
    tester,
  ) async {
    await tester.pumpWidget(
      MallangApp(
        audioFactory: fakeAudioController,
        cdtExporter: FakeCdtExporter(cdtPng),
      ),
    );
    await tapText(tester, '검사 시작');
    await tapText(tester, '데모 검사 시작');
    await drawOnCanvas(tester);
    await tester.ensureVisible(find.text('그림 제출'));
    await tester.tap(find.text('그림 제출'));
    await tester.tap(find.text('그림 제출'));
    await tester.pumpAndSettle();
    expect(find.text('그림 설명'), findsOneWidget);
    await tester.tap(find.byTooltip('검사 나가기'));
    await tester.pumpAndSettle();
    await tapText(tester, '계속 검사');
    expect(find.text('그림 설명'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '검사 중단'));
    await tester.pumpAndSettle();
    expect(find.text('선별검사 안내'), findsOneWidget);
  });
  testWidgets('large text remains scrollable without overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await completeFlow(tester);
    await tapText(tester, '인지 건강 프로그램 시작!');
    await tapText(tester, '돌아가기');
    await tapText(tester, '홈으로');
    expect(tester.takeException(), isNull);
  });
  testWidgets('background interrupts collecting session', (tester) async {
    await tester.pumpWidget(
      const MallangApp(audioFactory: fakeAudioController),
    );
    await tapText(tester, '검사 시작');
    await tapText(tester, '데모 검사 시작');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('새 검사 시작'), findsOneWidget);
    await tapText(tester, '새 검사 시작');
    expect(find.text('학습 단계 확인'), findsOneWidget);
  });
  testWidgets(
    'canvas survives rebuild, cancel cannot submit and redraw resets once',
    (tester) async {
      await tester.pumpWidget(
        MallangApp(
          audioFactory: fakeAudioController,
          cdtExporter: FakeCdtExporter(cdtPng),
        ),
      );
      await tapText(tester, '검사 시작');
      await tapText(tester, '데모 검사 시작');
      FilledButton submit() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '그림 제출'),
      );
      expect(submit().onPressed, isNull);
      final canvas = find.byKey(const Key('cdt_canvas'));
      await tester.ensureVisible(canvas);
      final gesture = await tester.startGesture(tester.getCenter(canvas));
      await gesture.moveBy(const Offset(20, 10));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(submit().onPressed, isNull);
      final drawing = tester
          .widget<CdtInputView>(find.byType(CdtInputView))
          .drawing;
      expect(drawing.strokes.single.status, CdtStrokeStatus.cancelled);
      final scroll = Scrollable.of(tester.element(canvas)).position;
      final before = scroll.pixels;
      await drawOnCanvas(tester);
      expect(
        scroll.pixels,
        before,
      ); // Drawing does not scroll the surrounding page.
      final points = drawing.strokes.last.points;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(
        tester.widget<CdtInputView>(find.byType(CdtInputView)).drawing,
        same(drawing),
      );
      expect(drawing.strokes.last.points, points);
      await tester.ensureVisible(find.text('다시 그리기'));
      await tester.tap(find.text('다시 그리기'));
      await tester.tap(find.text('다시 그리기'));
      await tester.pumpAndSettle();
      final fresh = tester
          .widget<CdtInputView>(find.byType(CdtInputView))
          .drawing;
      expect(fresh.attemptId, isNot(drawing.attemptId));
      expect(fresh.strokes, isEmpty);
      expect(find.text('2 / 6 · Demo protocol'), findsOneWidget);
      expect(submit().onPressed, isNull);
    },
  );
  testWidgets(
    'export error preserves canvas and submitted PNG can be previewed',
    (tester) async {
      final exporter = FakeCdtExporter(cdtPng)..fail = true;
      await tester.pumpWidget(
        MallangApp(audioFactory: fakeAudioController, cdtExporter: exporter),
      );
      await tapText(tester, '검사 시작');
      await tapText(tester, '데모 검사 시작');
      await drawOnCanvas(tester);
      await tapText(tester, '그림 제출');
      expect(
        find.text('PNG 생성에 실패했습니다. 그림은 유지됩니다. 다시 제출해주세요.'),
        findsOneWidget,
      );
      expect(find.text('시계 그리기 (CDT)'), findsOneWidget);
      exporter.fail = false;
      await tapText(tester, '그림 제출');
      expect(find.text('그림 설명'), findsOneWidget);
      expect(find.text('그림 수집 완료 · 데모 분석'), findsOneWidget);
      await tapText(tester, '수집한 그림 확인');
      expect(find.text('PNG · 640 × 640'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('그림 설명'), findsOneWidget);
    },
  );
}
