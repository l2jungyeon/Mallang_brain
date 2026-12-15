// 결과 분석 중 화면의 뇌 건강 꿀팁(2026-11-30 사용자 요청: 기다리는 동안 지루하지
// 않게). 저절로 넘어가고, 누르면 바로 넘어가며, 팁이 바뀌어도 카드 높이가 그대로이고,
// 360dp 폰에서 제목·설명이 모두 한 줄인지(화면 문구 규칙) 실제 글꼴로 본다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/presentation/health_tips.dart';

import 'screen_walk_support.dart';

/// 결과 분석 중 화면과 같은 폭(화면 360dp − 좌우 여백 20×2).
Widget _card(int index) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppGap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // 쪽마다 새 카드(같은 자리면 상태가 이어져 첫 팁이 바뀌지 않는다).
        children: [HealthTipCard(key: ValueKey(index), initialIndex: index)],
      ),
    ),
  ),
);

int _lines(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.text(keepAll(text)),
  );
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: keepAll(text).length),
  );
  return boxes.map((b) => b.top.round()).toSet().length;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('every tip fits one line per sentence on a 360dp phone', (
    tester,
  ) async {
    phoneView(tester);
    for (var i = 0; i < healthTips.length; i++) {
      await tester.pumpWidget(_card(i));
      final tip = healthTips[i];
      expect(_lines(tester, tip.title), 1, reason: '제목: ${tip.title}');
      expect(_lines(tester, tip.text), 1, reason: '설명: ${tip.text}');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('rotates by itself, tap skips ahead, card never resizes', (
    tester,
  ) async {
    phoneView(tester);
    await tester.pumpWidget(_card(0));
    final card = find.byKey(const ValueKey('health_tip_card'));
    final size = tester.getSize(card);
    // 번호('3 / 12')는 보이지 않고, 이름은 '말랑뇌 만들기 꿀팁'(2026-11-30).
    expect(find.textContaining(' / ${healthTips.length}'), findsNothing);
    expect(find.text('말랑뇌 만들기 꿀팁'), findsOneWidget);
    expect(find.text(keepAll(healthTips[0].title)), findsOneWidget);

    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(keepAll(healthTips[1].title)), findsOneWidget);
    expect(find.text(keepAll(healthTips[1].title)), findsOneWidget);
    expect(tester.getSize(card), size);

    await tester.tap(find.text('다음 꿀팁'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(keepAll(healthTips[2].title)), findsOneWidget);
    // 누르면 시간을 처음부터 다시 잰다: 7초 뒤에도 그대로, 8초에 다음.
    await tester.pump(const Duration(seconds: 7));
    expect(find.text(keepAll(healthTips[2].title)), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(keepAll(healthTips[3].title)), findsOneWidget);

    // 끝에서 처음으로 돌아간다.
    for (var i = 4; i < healthTips.length; i++) {
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSize(card), size);
    }
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(keepAll(healthTips[0].title)), findsOneWidget);

    // 화면을 떠나면 타이머도 멈춘다(남은 타이머가 있으면 시험이 실패한다).
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
