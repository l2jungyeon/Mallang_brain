import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/app_session.dart';
import 'package:mallang_brain/app/copy.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/screening/domain/analysis_failure.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';

import 'analysis_recovery_test.dart' show resultFixture;
import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'widget_test.dart' as flow;
import 'text_finder.dart';

class _RecoveryModule implements ScreeningModule {
  _RecoveryModule(this.error);
  Object? error;
  int submits = 0, polls = 0;
  @override
  Future<String> submit(SessionInput input) async {
    submits++;
    return 'synthetic_recovery_job';
  }

  @override
  Future<ScreeningResult> getStatus(String id) async {
    polls++;
    if (error != null) throw error!;
    return resultFixture();
  }

  @override
  Future<void> cancel(String id) async {}
}

const _boundary = Key('analysis_recovery_capture');

Future<void> _showFailure(
  WidgetTester tester,
  _RecoveryModule module, {
  AppSession? session,
  ThemeData? theme,
}) async {
  final screen = MaterialApp(
    key: UniqueKey(),
    theme: theme ?? buildAppTheme(),
    home: RepaintBoundary(
      key: _boundary,
      child: ScreeningFlow(
        module: module,
        cdtExporter: FakeCdtExporter(flow.cdtPng),
        audioFactory: fakeAudioController,
      ),
    ),
  );
  await tester.pumpWidget(
    session == null ? screen : AppSessionScope(session: session, child: screen),
  );
  await tester.pumpAndSettle();
  await flow.drawOnCanvas(tester);
  await flow.tapText(tester, '그림 제출');
  await flow.recordAndSubmit(tester);
  await flow.recordAndSubmit(tester);
}

void main() {
  setUpAll(() async => flow.cdtPng = await samplePng());

  testWidgets(
    'network recovery keeps completed result until the same job succeeds',
    (tester) async {
      final session = AppSession();
      addTearDown(session.dispose);
      final previous = resultFixture();
      session.rememberResult(previous);
      final module = _RecoveryModule(
        const ApiFailure('NETWORK_ERROR', retryable: true),
      );
      await _showFailure(tester, module, session: session);
      expect(
        findText(analysisFailureTitles[AnalysisFailure.connection]!),
        findsOneWidget,
      );
      await flow.revealText(tester, '다시 시도');
      expect(findText('다시 시도'), findsOneWidget);
      expect(findText(demoBanner), findsOneWidget);
      expect(session.latestResult, same(previous));
      module.error = null;
      await flow.tapText(tester, '다시 시도');
      await flow.revealText(tester, '체험용 예시 결과예요');
      expect(findText('체험용 예시 결과예요'), findsOneWidget);
      await flow.revealText(tester, '인지 건강 프로그램 시작!');
      expect(findText('인지 건강 프로그램 시작!'), findsOneWidget);
      expect(module.submits, 1);
      expect(module.polls, 2);
      expect(session.latestResult, isNot(same(previous)));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('expired session at 320px and 2x text offers only a fresh test', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final module = _RecoveryModule(
      const ApiFailure('ANALYSIS_NOT_FOUND', statusCode: 404),
    );
    await _showFailure(tester, module);
    expect(
      findText(analysisFailureTitles[AnalysisFailure.sessionExpired]!),
      findsOneWidget,
    );
    expect(findText('다시 시도'), findsNothing);
    await flow.tapText(tester, '새 검사 시작');
    await flow.revealText(tester, '시계 그리기');
    expect(findText('시계 그리기'), findsOneWidget);
    expect(
      findText(analysisFailureTitles[AnalysisFailure.sessionExpired]!),
      findsNothing,
    );
    expect(module.submits, 1);
    expect(module.polls, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('unknown private exception text is never rendered', (
    tester,
  ) async {
    final module = _RecoveryModule(
      StateError('synthetic_private_response_or_key'),
    );
    await _showFailure(tester, module);
    expect(
      findText(analysisFailureTitles[AnalysisFailure.unknown]!),
      findsOneWidget,
    );
    expect(findTextContaining('synthetic_private'), findsNothing);
    expect(findTextContaining('StateError'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('synthetic recovery screen examples for Progress', (
    tester,
  ) async {
    var font = 'Roboto';
    await tester.runAsync(() async {
      final korean = File('C:/Windows/Fonts/malgun.ttf');
      if (await korean.exists()) {
        await (FontLoader('RecoveryPreviewKorean')..addFont(
              Future.value(ByteData.sublistView(await korean.readAsBytes())),
            ))
            .load();
        font = 'RecoveryPreviewKorean';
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
      textTheme: base.textTheme.apply(fontFamily: font),
      appBarTheme: base.appBarTheme.copyWith(
        titleTextStyle: base.appBarTheme.titleTextStyle!.copyWith(
          fontFamily: font,
        ),
      ),
    );
    for (final entry in {
      'connection': const ApiFailure('NETWORK_ERROR', retryable: true),
      'timeout': const ApiFailure('NETWORK_TIMEOUT', retryable: true),
      'expired': const ApiFailure('ANALYSIS_NOT_FOUND', statusCode: 404),
    }.entries) {
      await _showFailure(tester, _RecoveryModule(entry.value), theme: theme);
      await tester.ensureVisible(findText('새 검사 시작'));
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_boundary),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final file = File('build/analysis_recovery_preview/${entry.key}.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
