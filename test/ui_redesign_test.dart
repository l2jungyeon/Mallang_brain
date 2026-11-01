import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_session.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/programs/adaptive_program.dart';
import 'package:mallang_brain/features/programs/program_journey_screen.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/screening/data/mock_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'widget_test.dart' as flow;

ScreeningResult fixtureResult() => ScreeningResult.fromJson(
  jsonDecode(File('assets/mock/screening_completed.json').readAsStringSync())
      as Map<String, dynamic>,
);

void smallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> example(WidgetTester tester, String name) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('build/ui_preview/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    flow.cdtPng = await samplePng();
  });

  test(
    'session accepts only completed results and is isolated per app run',
    () {
      final session = AppSession();
      addTearDown(session.dispose);
      final result = fixtureResult();
      session.rememberResult(result);
      for (final status in [
        JobStatus.queued,
        JobStatus.processing,
        JobStatus.failed,
        JobStatus.cancelled,
      ]) {
        session.rememberResult(
          ScreeningResult(
            analysisId: 'unfinished',
            status: status,
            tasks: [],
            domains: [],
            guidelineStatus: 'pending',
            guideline: null,
          ),
        );
        expect(session.latestResult, same(result));
      }
      final activity = programActivities.firstWhere((a) => a.maxLevel > 0);
      session.history.setLevel(activity, 1);
      final fresh = AppSession();
      addTearDown(fresh.dispose);
      expect(fresh.latestResult, isNull);
      expect(fresh.history.level(activity.kind), 0);
    },
  );

  testWidgets('long Korean page title wraps with the full system text scale', (
    tester,
  ) async {
    smallScreen(tester);
    const title = '인지 건강 프로그램';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const PageLayout(title: title, children: []),
      ),
    );
    final finder = find.text(title);
    final paragraph = tester.renderObject<RenderParagraph>(finder);
    expect(paragraph.textScaler.scale(20), 40);
    final lines = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: title.length),
    );
    expect(lines.length, greaterThan(1));
    final titleRect = tester.getRect(finder);
    final barRect = tester.getRect(find.byType(AppBar));
    expect(titleRect.top, greaterThanOrEqualTo(barRect.top));
    expect(titleRect.bottom, lessThanOrEqualTo(barRect.bottom));
    expect(titleRect.right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'program before screening opens the actual six-step instructions',
    (tester) async {
      smallScreen(tester);
      await tester.pumpWidget(
        MallangApp(
          audioFactory: fakeAudioController,
          cdtExporter: FakeCdtExporter(flow.cdtPng),
        ),
      );
      await flow.tapText(tester, '인지 건강 프로그램');
      expect(find.text('선별검사 안내'), findsOneWidget);
      expect(find.byType(ProgramJourneyScreen), findsNothing);
      expect(find.text('5개 검사 · 6개 진행 단계'), findsOneWidget);
      await tester.ensureVisible(find.text('데모 검사 시작'));
      await tester.tap(find.text('데모 검사 시작'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 6 · Demo protocol'), findsOneWidget);
      expect(find.text('미평가 · 실제 입력 없음'), findsOneWidget);
      await flow.tapText(tester, '학습 단계 확인');
      expect(find.text('2 / 6 · Demo protocol'), findsOneWidget);
      await flow.drawOnCanvas(tester);
      await flow.tapText(tester, '그림 제출');
      await flow.tapText(tester, '녹음 시작');
      await flow.tapText(tester, '녹음 정지');
      await flow.tapText(tester, '녹음 확인');
      await flow.tapText(tester, '녹음 제출');
      expect(find.text('4 / 6 · Demo protocol'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'home reuses result and levels after navigation and a cancelled new test',
    (tester) async {
      await flow.completeFlow(tester);
      final result = AppSessionScope.maybeOf(
        tester.element(find.byType(ScreeningFlow)),
      )!.latestResult;
      expect(result, isNotNull);
      await flow.tapText(tester, '인지 건강 프로그램 시작!');
      final initial = tester.widget<ProgramJourneyScreen>(
        find.byType(ProgramJourneyScreen),
      );
      expect(initial.result, same(result));
      final history = initial.history!;
      final activity = programActivities.firstWhere((a) => a.maxLevel > 0);
      history.setLevel(activity, 1);
      await flow.tapText(tester, '돌아가기');
      await flow.tapText(tester, '홈으로');
      await flow.tapText(tester, '검사 시작');
      await flow.tapText(tester, '데모 검사 시작');
      await tester.tap(find.byTooltip('검사 나가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '검사 중단'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await flow.tapText(tester, '인지 건강 프로그램');
      final resumed = tester.widget<ProgramJourneyScreen>(
        find.byType(ProgramJourneyScreen),
      );
      expect(resumed.result, same(result));
      expect(resumed.history, same(history));
      expect(resumed.history!.level(activity.kind), 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const MallangApp());
      await flow.tapText(tester, '인지 건강 프로그램');
      expect(find.text('선별검사 안내'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'small screen enlarged partial result and failure keep accessible actions',
    (tester) async {
      smallScreen(tester);
      await flow.completeFlow(tester, scenario: '부분 결과 데모');
      expect(find.text('의미 유창성 (SFT) · 평가 불가 · 데이터 부족'), findsOneWidget);
      await flow.tapText(tester, '인지 건강 프로그램 시작!');
      await flow.tapText(tester, '시작!');
      await flow.tapText(tester, '활동 시작');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('nonpersonal home result and program screen examples', (
    tester,
  ) async {
    // Optional local fonts make examples readable; no system font is bundled
    // or copied into the app. Layout tests above retain Flutter's test font.
    await tester.runAsync(() async {
      final korean = File('C:/Windows/Fonts/malgun.ttf');
      if (await korean.exists()) {
        final bytes = ByteData.sublistView(await korean.readAsBytes());
        await (FontLoader(
          'UiExampleKorean',
        )..addFont(Future.value(bytes))).load();
      }
      final icons = File(
        'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      );
      if (await icons.exists()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(await icons.readAsBytes())),
            ))
            .load();
      }
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final base = buildAppTheme();
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'UiExampleKorean'),
      appBarTheme: base.appBarTheme.copyWith(
        titleTextStyle: base.appBarTheme.titleTextStyle!.copyWith(
          fontFamily: 'UiExampleKorean',
        ),
      ),
    );
    Widget preview(Widget home) =>
        MaterialApp(key: UniqueKey(), theme: theme, home: home);
    await tester.pumpWidget(
      preview(HomeScreen(cdtExporter: FakeCdtExporter(flow.cdtPng))),
    );
    await tester.pumpAndSettle();
    await example(tester, 'home');
    await tester.pumpWidget(
      preview(
        ScreeningFlow(
          module: MockScreeningModule(
            delay: Duration.zero,
            bundle: flow.FixtureBundle(),
          ),
          cdtExporter: FakeCdtExporter(flow.cdtPng),
          audioFactory: fakeAudioController,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await flow.drawOnCanvas(tester);
    await flow.tapText(tester, '그림 제출');
    await flow.recordAndSubmit(tester);
    await flow.recordAndSubmit(tester);
    await tester.ensureVisible(find.text('데모 결과 · 실제 분석 아님'));
    await tester.pumpAndSettle();
    await example(tester, 'result');
    await tester.pumpWidget(
      preview(
        ProgramJourneyScreen(
          result: fixtureResult(),
          repository: MockProgramRepository(flow.FixtureBundle()),
          history: MemoryProgramHistoryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await example(tester, 'program');
    expect(tester.takeException(), isNull);
  });
}
