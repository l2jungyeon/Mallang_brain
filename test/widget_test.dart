import 'audio_test_support.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:io';
import 'dart:convert';

import 'package:mallang_brain/features/screening/presentation/audio_input_view.dart';
import 'package:mallang_brain/features/screening/presentation/health_tips.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';

import 'cdt_test_support.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_input_view.dart';
import 'package:mallang_brain/features/screening/presentation/model_result_view.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';

import 'text_finder.dart';

late Uint8List cdtPng;

Future<void> skipCdtPractice(WidgetTester tester) async {
  final skip = findText('연습 건너뛰기');
  if (skip.evaluate().isEmpty) return;
  await tester.ensureVisible(skip);
  await tester.tap(skip);
  await tester.pumpAndSettle();
}

Future<void> drawOnCanvas(WidgetTester tester) async {
  await skipCdtPractice(tester);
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

/// 스크롤 대신 쪽을 넘기는 화면: [text] 가 보일 때까지 '다음'(없으면 '이전')을 누른다.
Future<void> revealText(WidgetTester tester, String text) async {
  Future<bool> turn(String label) async {
    final button = label == '다음'
        ? find.widgetWithText(FilledButton, label)
        : find.widgetWithText(OutlinedButton, label);
    if (label == '이전' &&
        button.evaluate().isEmpty &&
        find.byTooltip('이전').evaluate().isNotEmpty) {
      // 결과 마지막 쪽은 아래 '이전'이 없고 왼쪽 위 화살표가 이전(2026-11-30).
      await tester.tap(find.byTooltip('이전'));
      await tester.pumpAndSettle();
      return true;
    }
    if (button.evaluate().isEmpty ||
        tester.widget<ButtonStyleButton>(button.first).onPressed == null) {
      return false;
    }
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    return true;
  }

  for (var i = 0; i < 16 && findText(text).evaluate().isEmpty; i++) {
    if (!await turn('다음')) break;
  }
  for (var i = 0; i < 16 && findText(text).evaluate().isEmpty; i++) {
    if (!await turn('이전')) break;
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  await revealText(tester, text);
  final finder = findText(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  if (text == '검사 시작하기' && findText('다 외웠어요').evaluate().isNotEmpty) {
    await tapText(tester, '다 외웠어요');
    await tapText(tester, '기억나는 단어 없음');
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
    expect(findText(early), findsOneWidget);
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: findText(early),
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
  await tapText(tester, '다시 듣기');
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
      screeningPlan: defaultScreeningPlan,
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
  await tapText(tester, '검사 시작하기');
  await revealText(tester, '시계 그리기');
  expect(findText('시계 그리기'), findsOneWidget);
  await drawOnCanvas(tester);
  await tapText(tester, '그림 제출');
  await revealText(tester, '그림 설명');
  expect(findText('그림 설명'), findsOneWidget);
  await recordAndSubmit(tester);
  await revealText(tester, '동물 이름 말하기');
  expect(findText('동물 이름 말하기'), findsOneWidget);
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
    (json['guideline'] as Map<String, dynamic>)
      ..['mci_level'] = 3
      ..['mci_reason'] = '말하기 검사와 시계 그림에서 신호가 함께 보였어요.';
    (json['guideline'] as Map<String, dynamic>)['speech_notes'] = [
      {'task_type': 'semantic_fluency', 'text': '동물 이름을 쉬지 않고 이어서 떠올리셨어요.'},
    ];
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

/// Server whose LLM explanation arrives on a later poll: the result screen
/// waits on a loading screen until it does.
class PendingGuidelineModule extends MixedResultModule {
  int calls = 0;
  bool sawLoading = false;
  bool sawTips = false;
  @override
  Future<ScreeningResult> getStatus(String id) async {
    calls++;
    if (calls == 3) {
      sawLoading = findText('결과 분석 중…').evaluate().isNotEmpty;
      sawTips = find.byType(HealthTipCard).evaluate().isNotEmpty;
    }
    final ready = await super.getStatus(id);
    if (calls >= 3) return ready;
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    json['analysis_mode'] = 'mixed';
    json['guideline_status'] = 'pending';
    json['guideline'] = null;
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
  testWidgets('built-in park scene stays when no server picture', (
    tester,
  ) async {
    await completeFlow(tester);
    // Default mock module has no picture source: nothing about Cookie Theft.
    expect(findTextContaining('Cookie Theft'), findsNothing);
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
    // 맨 위 '선별 참고 결과 · 진단 아님' 줄은 없다(2026-11-30). 진단 아님 안내는
    // 한눈에 보기 아래 '선별 참고용이며 의학적 진단이 아니에요.'.
    await revealText(tester, '3단계 · MCI 위험');
    expect(findText('선별 참고 결과 · 진단 아님'), findsNothing);
    expect(findTextContaining('선별 참고용이며 의학적 진단이 아니에요.'), findsOneWidget);
    expect(findText('데모 결과 · 실제 분석 아님'), findsNothing);
    // 결과 첫 화면: LLM 종합 판정(MCI 선별 단계)과 이유 한 문장.
    expect(findText('3단계 · MCI 위험'), findsOneWidget);
    expect(findText('말하기 검사와 시계 그림에서 신호가 함께 보였어요.'), findsOneWidget);
    await revealText(tester, '동물 이름 말하기 · 분석 완료');
    expect(findText('동물 이름 말하기 · 분석 완료'), findsOneWidget);
    await revealText(tester, 'MCI 가능성 0.42 (0–1)');
    expect(findText('MCI 가능성 0.42 (0–1)'), findsOneWidget);
    // 결과가 나온 음성 검사는 한계 문구 목록을 숨기고, 말랑이 판단을 같은 쪽에 보여 준다.
    expect(
      findText('· ${qualityFlagNotes['threshold_not_calibrated_for_korean']}'),
      findsNothing,
    );
    // 말랑이의 말하기 판단(LLM)은 검사 쪽이 아니라 뒤 '말랑이의 결과 설명'에서
    // 동물 이름 말하기 카드에 함께 나온다(2026-11-30 사용자 요청).
    expect(findText('말랑이가 판단한 음성검사'), findsNothing);
    expect(findText('동물 이름을 쉬지 않고 이어서 떠올리셨어요.'), findsNothing);
    await revealText(tester, '그림 설명 · 평가 불가 · 데이터 부족');
    expect(findText('그림 설명 · 평가 불가 · 데이터 부족'), findsOneWidget);
    await revealText(tester, '· 녹음에 소리가 거의 없어요 · 마이크를 확인해 주세요');
    expect(findText('· 녹음에 소리가 거의 없어요 · 마이크를 확인해 주세요'), findsOneWidget);
    await revealText(tester, '시계 그리기 · 데모 분석 완료');
    expect(findText('시계 그리기 · 데모 분석 완료'), findsOneWidget);
    // 영역별 결과 줄 아래에 단계를 정한 근거 검사가 나온다.
    await revealText(tester, '근거: 그림 설명 · 동물 이름 말하기');
    expect(findText('근거: 그림 설명 · 동물 이름 말하기'), findsOneWidget);
    await revealText(tester, '동물 이름을 쉬지 않고 이어서 떠올리셨어요.');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('guide_task_semantic_fluency')),
        matching: findText('동물 이름을 쉬지 않고 이어서 떠올리셨어요.'),
      ),
      findsOneWidget,
    );
  });
  setUpAll(() async {
    cdtPng = await samplePng();
  });
  testWidgets('result waits on a loading screen until the explanation', (
    tester,
  ) async {
    final module = PendingGuidelineModule();
    await completeFlow(tester, module: module);
    expect(module.sawLoading, isTrue);
    // 기다리는 동안 뇌 건강 꿀팁을 보여 준다(2026-11-30).
    expect(module.sawTips, isTrue);
    await revealText(tester, '3단계 · MCI 위험');
    expect(findText('3단계 · MCI 위험'), findsOneWidget);
    expect(findText('결과 분석 중…'), findsNothing);
  });
  testWidgets('start screen shows the app name, then home', (tester) async {
    await tester.pumpWidget(
      const MallangApp(splashDuration: Duration(milliseconds: 500)),
    );
    expect(find.text('말랑뇌'), findsOneWidget);
    expect(find.text('검사 시작'), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('말랑말랑, 오늘의 뇌 건강 체크'), findsNothing);
  });
  testWidgets('result list renders expanded missing tasks as unassessed', (
    tester,
  ) async {
    await completeFlow(tester, module: ExpandedResultModule());
    await revealText(tester, '선 잇기 · 미평가 · 결과 없음');
    expect(findText('선 잇기 · 미평가 · 결과 없음'), findsOneWidget);
    await revealText(tester, '단어 회상 · 미평가 · 결과 없음');
    expect(findText('단어 회상 · 미평가 · 결과 없음'), findsOneWidget);
    await revealText(tester, '데모 결과 · 실제 분석 아님');
    expect(findText('데모 결과 · 실제 분석 아님'), findsOneWidget);
  });
  testWidgets('three tasks, results, guidelines, programs and fresh start', (
    tester,
  ) async {
    await completeFlow(tester);
    await revealText(tester, '데모 결과 · 실제 분석 아님');
    expect(findText('데모 결과 · 실제 분석 아님'), findsOneWidget);
    await revealText(tester, '일화 기억 (단어 회상) · 미평가');
    expect(findText('일화 기억 (단어 회상) · 미평가'), findsOneWidget);
    await revealText(tester, '처리속도 · 미평가');
    expect(findText('처리속도 · 미평가'), findsOneWidget);
    await revealText(tester, '주의 · 미평가');
    expect(findText('주의 · 미평가'), findsOneWidget);
    await revealText(tester, '말랑이의 결과 설명');
    expect(findText('말랑이의 결과 설명'), findsOneWidget);
    expect(findText('가이드라인 보기'), findsNothing);
    await tapText(tester, '인지 건강 프로그램 시작!');
    await revealText(tester, '시작!');
    expect(findText('시작!'), findsOneWidget);
    expect(findText('인지 프로그램 목록'), findsNothing);
    await tapText(tester, '돌아가기');
    await tapText(tester, '홈으로');
    await tapText(tester, '검사 시작');
    await tapText(tester, '검사 시작하기');
    await revealText(tester, '1 / 3 단계');
    expect(findText('1 / 3 단계'), findsOneWidget);
  });
  testWidgets('error fixture retry preserves flow', (tester) async {
    await completeFlow(tester, scenario: '오류 데모 (첫 조회 실패 → 재시도 성공)');
    await revealText(tester, '다시 시도');
    expect(findText('다시 시도'), findsOneWidget);
    await tapText(tester, '다시 시도');
    await revealText(tester, '체험용 예시 결과예요');
    expect(findText('체험용 예시 결과예요'), findsOneWidget);
  });
  testWidgets('partial result and guideline failure stay distinct', (
    tester,
  ) async {
    await completeFlow(tester, scenario: '부분 결과 데모');
    // 일부 결과 안내 카드·'남은 결과 다시 받기'는 없다(2026-11-30). 빠진 검사는
    // 검사별 결과에 이유와 함께 나온다.
    await revealText(tester, '체험용 예시 결과예요');
    expect(findText('일부 결과만 제공됩니다'), findsNothing);
    expect(findText('남은 결과 다시 받기'), findsNothing);
    await revealText(tester, '동물 이름 말하기 · 평가 불가 · 데이터 부족');
    expect(findText('동물 이름 말하기 · 평가 불가 · 데이터 부족'), findsOneWidget);
    await revealText(tester, '결과 설명을 만들지 못했어요.\n앞쪽의 검사별·영역별 결과는 그대로 볼 수 있어요.');
    expect(
      findText('결과 설명을 만들지 못했어요.\n앞쪽의 검사별·영역별 결과는 그대로 볼 수 있어요.'),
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
    await tapText(tester, '검사 시작하기');
    await drawOnCanvas(tester);
    await tester.ensureVisible(findText('그림 제출'));
    await tester.tap(findText('그림 제출'));
    await tester.tap(findText('그림 제출'));
    await tester.pumpAndSettle();
    await revealText(tester, '그림 설명');
    expect(findText('그림 설명'), findsOneWidget);
    await tester.tap(find.byTooltip('검사 나가기'));
    await tester.pumpAndSettle();
    await tapText(tester, '계속 검사');
    await revealText(tester, '그림 설명');
    expect(findText('그림 설명'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '검사 중단'));
    await tester.pumpAndSettle();
    await revealText(tester, '선별검사 안내');
    expect(findText('선별검사 안내'), findsOneWidget);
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
    await tapText(tester, '검사 시작하기');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await revealText(tester, '새 검사 시작');
    expect(findText('새 검사 시작'), findsOneWidget);
    await tapText(tester, '새 검사 시작');
    await revealText(tester, '다 외웠어요');
    expect(findText('다 외웠어요'), findsOneWidget);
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
      await tapText(tester, '검사 시작하기');
      await skipCdtPractice(tester);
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
      // 화면에 스크롤이 없다: 그리기가 페이지를 움직일 수 없다.
      expect(Scrollable.maybeOf(tester.element(canvas)), isNull);
      await drawOnCanvas(tester);
      final points = drawing.strokes.last.points;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(
        tester.widget<CdtInputView>(find.byType(CdtInputView)).drawing,
        same(drawing),
      );
      expect(drawing.strokes.last.points, points);
      await tester.ensureVisible(findText('다시 그리기'));
      await tester.tap(findText('다시 그리기'));
      await tester.tap(findText('다시 그리기'));
      await tester.pumpAndSettle();
      final fresh = tester
          .widget<CdtInputView>(find.byType(CdtInputView))
          .drawing;
      expect(fresh.attemptId, isNot(drawing.attemptId));
      expect(fresh.strokes, isEmpty);
      await revealText(tester, '2 / 6 단계');
      expect(findText('2 / 6 단계'), findsOneWidget);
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
      await tapText(tester, '검사 시작하기');
      await drawOnCanvas(tester);
      await tapText(tester, '그림 제출');
      expect(findText('저장하지 못했어요. 그림 제출을 다시 눌러 주세요.'), findsOneWidget);
      await revealText(tester, '시계 그리기');
      expect(findText('시계 그리기'), findsOneWidget);
      exporter.fail = false;
      await tapText(tester, '그림 제출');
      await revealText(tester, '그림 설명');
      expect(findText('그림 설명'), findsOneWidget);
      await revealText(tester, '그림 수집 완료 (개발용 확인)');
      expect(findText('그림 수집 완료 (개발용 확인)'), findsOneWidget);
      await tapText(tester, '수집한 그림 확인');
      await revealText(tester, 'PNG · 640 × 640');
      expect(findText('PNG · 640 × 640'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await revealText(tester, '그림 설명');
      expect(findText('그림 설명'), findsOneWidget);
    },
  );
}
