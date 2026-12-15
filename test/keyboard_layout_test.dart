import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/presentation/q5_input_view.dart';

import 'text_finder.dart';

/// 2026-11-25 실기기(Galaxy A25): 회상 입력칸을 누르면 키보드가 뜨자마자 닫혀
/// 글자를 쓸 수 없었다. 키보드로 높이가 줄면 TaskLayout 이 '낮은 화면' 모드로
/// 바뀌며 입력칸을 새로 만들어 포커스가 풀렸다.
void main() {
  testWidgets('recall input keeps focus and keyboard when the keyboard opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FitPage(
          title: '단어 회상',
          header: const StepProgress(position: 6, total: 6),
          body: RecallInputView(
            learning: false,
            onSubmit: (answer) => submitted = answer,
          ),
          bottom: OutlinedButton(onPressed: () {}, child: const Text('검사 중단')),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final before = tester.state(find.byType(EditableText));
    expect(tester.testTextInput.isVisible, isTrue);

    // 키보드가 화면 아래 300dp 를 덮는다.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2.625);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(EditableText)), same(before));
    expect(tester.testTextInput.isVisible, isTrue);
    // 키보드가 떠 있는 동안에는 진행 표시·중단 버튼과 긴 설명을 접는다.
    expect(findText('6 / 6 단계'), findsNothing);
    expect(findText('검사 중단'), findsNothing);
    expect(findTextContaining('띄어쓰기나 쉼표로'), findsNothing);
    expect(findText('다 적었어요'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.testTextInput.enterText('사과 기차');
    await tester.pump();
    await tester.tap(findText('다 적었어요'));
    expect(submitted, '사과 기차');
  });

  testWidgets('ScaleToFit fills the width whether it grows or shrinks', (
    tester,
  ) async {
    const content = Key('content');
    Future<Rect> drawn(int lines) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 400,
              height: 600,
              child: ScaleToFit(
                maxScale: 1.25,
                child: Column(
                  key: content,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < lines; i++)
                      const SizedBox(height: 40, width: double.infinity),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      return tester.getRect(find.byKey(content));
    }

    // 내용이 적으면 1.25배까지 키운다(폭은 화면 폭 그대로).
    final small = await drawn(3);
    expect(small.width, closeTo(400, 0.5));
    expect(small.height, closeTo(120 * 1.25, 0.5));
    // 넘치면 줄이되 폭은 그대로 쓰고 높이에 맞춘다.
    final large = await drawn(30);
    expect(large.width, closeTo(400, 0.5));
    expect(large.height, lessThanOrEqualTo(600.5));
    expect(large.height, greaterThan(590));
  });

  testWidgets(
    'ScaleToFit grows only while rows and line breaks stay the same',
    (tester) async {
      // 실기기: 한 줄에 4개이던 선 잇기 예시가 키우면서 3+1 로 깨졌다.
      const content = Key('row');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 280,
              height: 600,
              child: ScaleToFit(
                maxScale: 1.25,
                child: Wrap(
                  key: content,
                  spacing: 10,
                  children: [
                    for (var i = 0; i < 4; i++)
                      const SizedBox(width: 60, height: 60),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(content));
      // 4개가 한 줄(270)에 그대로 있고, 폭 280 을 넘지 않는 만큼만 커진다.
      expect(rect.height, lessThan(70));
      expect(rect.height, greaterThanOrEqualTo(60));
      expect(rect.width, lessThanOrEqualTo(280.5));
    },
  );

  testWidgets('TMT order demo plays, then rests on the finished example', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: SizedBox(width: 360, height: 360, child: TmtOrderDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);
    await tester.pumpAndSettle();
    // 3번 보여 준 뒤에는 손가락 없이 완성된 모습으로 멈춘다.
    expect(find.byIcon(Icons.touch_app_rounded), findsNothing);
    for (final label in ['1', '가', '2', '나']) {
      expect(findText(label), findsOneWidget);
    }
    // 누르면 다시 보여 준다.
    await tester.tap(find.byType(TmtOrderDemo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
