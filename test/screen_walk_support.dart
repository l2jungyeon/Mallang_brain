// 주요 화면을 차례로 지나가는 공용 길(2026-11-30 UI 통일).
// - test/ui_consistency_test.dart: 화면마다 배율·자리 고정을 검사한다.
// - tool/screens/screen_tour_test.dart: 같은 길로 화면을 PNG 로 남긴다.
//
// 기기 조건은 실기기 캡처와 같다: 1080×2340 px, 3배(360×780 dp), 상태 표시줄
// 30 dp · 아래 버튼줄 48 dp, 글자 크기 1.0, 실제 글꼴(Pretendard).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_config.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'text_finder.dart';
import 'widget_test.dart' as flow;

/// 화면 하나에 도착했을 때 부르는 함수(이름은 화면 이름).
typedef ScreenVisit = Future<void> Function(String name);

/// 앱 글꼴(Pretendard)과 아이콘 글꼴을 불러온다. 기본 시험 글꼴은 글자 폭·높이가
/// 달라 실제 화면의 줄바꿈·배율과 다르게 나온다.
Future<void> loadAppFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  const fonts = 'assets/fonts/pretendard';
  await load(appFontFamily, [
    for (final w in ['Regular', 'Medium', 'Bold', 'ExtraBold'])
      '$fonts/Pretendard-$w.otf',
  ]);
  // flutter_tester 는 <flutter>/bin/cache/artifacts/engine/... 에 있다.
  final exe = Platform.resolvedExecutable;
  final at = exe.indexOf('/bin/cache/');
  if (at < 0) return;
  final icons = File(
    '${exe.substring(0, at)}/bin/cache/artifacts/material_fonts/'
    'MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) await load('MaterialIcons', [icons.path]);
}

/// 팀 실기기(360×780 dp)와 같은 화면.
void phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 90, bottom: 144);
  tester.view.viewPadding = const FakeViewPadding(top: 90, bottom: 144);
  addTearDown(tester.view.reset);
}

/// 지금 보이는 '한 화면 맞춤'(ScaleToFit) 배율들. 아래에 깔린 이전 화면(Offstage)은
/// 빼고, 화면에 그려진 것만 센다(가운데가 빈 칸이어도 빠지지 않게 hitTestable 은
/// 쓰지 않는다).
/// 활동의 도형·기호 자극 칸(stimulus_fit)은 글이 아닌 그림이라 칸에 맞춰 줄어도 된다.
List<double> visibleScales() => [
  for (final element in find.byType(ScaleToFit).evaluate())
    if ((element.renderObject! as RenderBox).hasSize &&
        find
            .ancestor(
              of: find.byElementPredicate((e) => e == element),
              matching: find.byKey(const ValueKey('stimulus_fit')),
            )
            .evaluate()
            .isEmpty &&
        (element.widget.key != const ValueKey('stimulus_fit')))
      (element.renderObject! as RenderScaleToFit).scale,
];

/// 홈 → 검사 안내 3쪽 → 동의 체크(서버 모드: 동의 칸이 있는 화면).
Future<void> walkConsent(WidgetTester tester, ScreenVisit at) async {
  showDevInfo = false;
  addTearDown(() => showDevInfo = true);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      home: HomeScreen(
        cdtExporter: FakeCdtExporter(flow.cdtPng),
        config: const AppConfig(transport: AnalysisTransport.http),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await at('home');
  await tester.tap(findText('검사 시작'));
  await tester.pumpAndSettle();
  await at('guide_1');
  await tester.tap(find.widgetWithText(FilledButton, '다음'));
  await tester.pumpAndSettle();
  await at('guide_2');
  await tester.tap(find.widgetWithText(FilledButton, '다음'));
  await tester.pumpAndSettle();
  await at('consent_unchecked');
  await tester.tap(find.byType(CheckboxListTile));
  await tester.pumpAndSettle();
  await at('consent_checked');
}

Future<void> _tapCell(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(OutlinedButton, label));
  await tester.pump();
}

/// 체험 모드 검사 6단계 → 결과 모든 쪽 → 인지 건강 프로그램 시연 6유형.
/// 녹음·선 잇기는 상태가 바뀌는 순간마다 들른다.
Future<void> walkFlow(WidgetTester tester, ScreenVisit at) async {
  // release(APK)처럼 개발 정보 줄을 숨긴다(kDebugMode 전용 버튼은 남는다).
  showDevInfo = false;
  addTearDown(() => showDevInfo = true);
  await tester.pumpWidget(
    MallangApp(
      audioFactory: fakeAudioController,
      cdtExporter: FakeCdtExporter(flow.cdtPng),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('검사 시작'));
  await tester.pumpAndSettle();
  await flow.revealText(tester, '검사 시작하기');
  await tester.tap(findText('검사 시작하기'));
  await tester.pumpAndSettle();
  await at('learning');
  await flow.tapText(tester, '다 외웠어요');
  await at('recall_now');
  await tester.enterText(find.byType(TextField), '우산 사과');
  await tester.pump();
  await flow.tapText(tester, '다 적었어요');
  await tester.pumpAndSettle();
  await at('cdt_practice');
  await flow.skipCdtPractice(tester);
  await at('cdt');
  await flow.drawOnCanvas(tester);
  await flow.tapText(tester, '그림 제출');
  await at('picture');
  await flow.tapText(tester, '녹음 시작');
  await at('picture_recording');
  await flow.tapText(tester, '녹음 정지');
  await at('picture_stopped');
  await flow.tapText(tester, '다시 듣기');
  await flow.tapText(tester, '녹음 제출');
  await at('fluency');
  await flow.recordAndSubmit(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await at('tmt_intro');
  await tester.tap(findText('선 잇기 시작'));
  await tester.pump();
  await at('tmt_board');
  await _tapCell(tester, '가');
  await at('tmt_wrong_once');
  for (var i = 0; i < tmtEarlyTerminationMinimumErrors - 1; i++) {
    await _tapCell(tester, '가');
  }
  await at('tmt_early_stop_offer');
  for (final label in demoTmtLabels) {
    await _tapCell(tester, label);
  }
  await tester.pumpAndSettle();
  await at('recall_late');
  await tester.enterText(find.byType(TextField), '우산');
  await tester.pump();
  await tester.tap(findText('다 적었어요'));
  // 체험 모드 분석(0.7초) 동안의 '결과 분석 중' 화면(뇌 건강 꿀팁).
  await tester.pump(const Duration(milliseconds: 300));
  await at('analyzing');
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  for (var page = 1; page <= 12; page++) {
    await at('result_$page');
    final next = find.widgetWithText(FilledButton, '다음');
    if (next.evaluate().isEmpty ||
        tester.widget<FilledButton>(next.first).onPressed == null) {
      break;
    }
    await tester.tap(next.first);
    await tester.pumpAndSettle();
  }
  // 인지 건강 프로그램: 시연용 유형을 한 문제씩(첫 번째 보기를 고른다).
  await tester.tap(findText('인지 건강 프로그램 시작!'));
  await tester.pumpAndSettle();
  await at('program_home');
  await tester.tap(findText('시연용'));
  await tester.pumpAndSettle();
  const choice = ValueKey('preview_choice_0');
  for (var n = 1; n <= 6; n++) {
    final start = findText('활동 시작');
    if (start.evaluate().isEmpty) break;
    await at('activity_${n}_ready');
    await tester.tap(start);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (find.byKey(choice).evaluate().isNotEmpty) break;
    }
    await at('activity_${n}_active');
    if (find.byKey(choice).evaluate().isEmpty) break;
    await tester.tap(find.byKey(choice).first);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await at('activity_${n}_answered');
    final done = find.byType(FilledButton);
    if (done.evaluate().isEmpty) break;
    await tester.tap(done.first);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }
  await at('program_end');
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}
