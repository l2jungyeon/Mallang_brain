// 2026-11-30 사용자 요청 묶음: 출처는 홈 한 곳에, 결과 마지막 쪽은 아래 '이전' 없이
// 왼쪽 위 화살표가 이전, '이렇게 해 보세요'에 꿀팁·프로그램, 활동은 길 지도와
// 맨 아래 같은 자리의 버튼, 규칙 바꿔 고르기는 규칙·모양을 나눠서.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_screen.dart';
import 'package:mallang_brain/features/programs/preview/training_visuals.dart';

import 'cdt_test_support.dart';
import 'screen_walk_support.dart';
import 'text_finder.dart';
import 'widget_test.dart' as flow;

Future<void> _activity(WidgetTester tester, PreviewKind kind) async {
  phoneView(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: QuizPreviewScreen(
        spec: trainingSpecs.firstWhere((s) => s.kind == kind),
        training: true,
        progress: (index: 2, total: 8),
        onFinished: (_) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('활동 시작'));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    flow.cdtPng = await samplePng();
    await loadAppFonts();
  });

  testWidgets('credits live behind the home info button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: HomeScreen(cdtExporter: FakeCdtExporter(flow.cdtPng)),
      ),
    );
    await tester.tap(find.byTooltip('출처·저작권'));
    await tester.pumpAndSettle();
    expect(findText('출처·저작권'), findsOneWidget);
    expect(findTextContaining('MultiPic v9'), findsOneWidget);
    expect(findTextContaining('Cookie Theft'), findsOneWidget);
    expect(findTextContaining('치매예방수칙 3·3·3'), findsOneWidget);
  });

  testWidgets(
    'result tips page lists guide, tip and program; last page backs up '
    'with the top-left arrow',
    (tester) async {
      await flow.completeFlow(tester);
      await flow.revealText(tester, '이렇게 해 보세요');
      // 보라 번호 목록: 말랑이의 안내 → 뇌 건강 꿀팁 → 인지 건강 프로그램(버튼 없음).
      final labels = [
        for (final card in tester.widgetList<StepCard>(find.byType(StepCard)))
          card.label,
      ];
      expect(labels.first, '말랑이의 안내');
      expect(labels.sublist(labels.length - 2), ['말랑뇌 만들기 꿀팁', '인지 건강 프로그램']);
      expect(findText('인지 건강 프로그램 시작!'), findsNothing);

      await flow.revealText(tester, '꼭 알아 두세요');
      // 마지막 쪽: 아래 '이전' 없음, 왼쪽 위 화살표가 '이전'.
      expect(find.widgetWithText(OutlinedButton, '이전'), findsNothing);
      final arrow = find.byTooltip('이전');
      expect(arrow, findsOneWidget);
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      expect(findText('꼭 알아 두세요'), findsNothing);
      expect(findText('이렇게 해 보세요'), findsOneWidget);
    },
  );

  testWidgets('rule switch: rule above shapes, answers where next appears', (
    tester,
  ) async {
    await _activity(tester, PreviewKind.ruleSwitch);
    expect(find.byKey(const ValueKey('roadmap_current')), findsOneWidget);
    final rule = tester.widget<Text>(
      find.byKey(const ValueKey('rule_switch_rule')),
    );
    expect(rule.data, startsWith('규칙: '));
    expect(
      tester.getRect(find.byKey(const ValueKey('rule_switch_rule'))).bottom,
      lessThan(
        tester.getRect(find.byKey(const ValueKey('rule_switch_shapes'))).top,
      ),
    );
    final choice = find.byKey(const ValueKey('preview_choice_0'));
    final answerBottom = tester.getRect(choice).bottom;
    await tester.tap(choice);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final next = find.widgetWithText(FilledButton, '활동 결과 보기');
    expect(next, findsOneWidget);
    expect(tester.getRect(next).bottom, closeTo(answerBottom, 0.5));
    await _close(tester);
  });

  testWidgets('grid copy fills chosen cells with the app purple', (
    tester,
  ) async {
    await _activity(tester, PreviewKind.gridCopy);
    final cells = find.descendant(
      of: find.byType(CopyGrid).last,
      matching: find.byType(Material),
    );
    expect(cells, findsWidgets);
    await tester.tap(cells.first);
    await tester.pump();
    expect(tester.widget<Material>(cells.first).color, AppColors.primary);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
