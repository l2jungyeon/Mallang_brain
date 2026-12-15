// 결과 화면(2026-11-30 사용자 요청):
// - 시계 그림을 누르면 전체 화면으로 크게, 아무 곳이나 누르면 다시 작아진다.
// - 말랑이가 본 그림(drawing_note)·말하기 판단(speech_notes)은 검사 쪽에 따로 두지 않고
//   뒤 '말랑이의 결과 설명'에서 그 검사 카드에 함께 쓴다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';

import 'text_finder.dart';

// 1×1 흰 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
);

ScreeningResult _result(Map<String, Object?> guideline) {
  final json = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  (json['guideline'] as Map<String, dynamic>).addAll(guideline);
  return ScreeningResult.fromJson(json);
}

void main() {
  for (final size in const [Size(360, 640), Size(390, 664), Size(360, 780)]) {
    testWidgets(
      '$size: tapping the drawing opens it full screen; any tap closes',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(body: DrawingThumb(png: _png, size: 124)),
          ),
        );
        expect(find.byKey(const ValueKey('drawing_full_screen')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('drawing_thumb')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('drawing_full_screen')),
          findsOneWidget,
        );
        // 그림이 화면 폭(여백 8씩)을 꽉 채운다.
        final image = tester.getRect(
          find.descendant(
            of: find.byKey(const ValueKey('drawing_full_screen')),
            matching: find.byType(Image),
          ),
        );
        expect(image.width, size.width - 16);
        expect(image.height, image.width);
        expect(findText('아무 곳이나 누르면 작아져요'), findsOneWidget);
        // 그림 위가 아니라 화면 구석을 눌러도 닫힌다.
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('drawing_full_screen')), findsNothing);
        // 그림을 눌러도 닫힌다.
        await tester.tap(find.byKey(const ValueKey('drawing_thumb')));
        await tester.pumpAndSettle();
        await tester.tapAt(image.center);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('drawing_full_screen')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('drawing and speech notes join their task card in 말랑이의 결과 설명', (
    tester,
  ) async {
    final result = _result({
      'task_notes': [
        {'task_type': 'clock_drawing', 'text': '시계를 끝까지 그리셨어요.'},
        {'task_type': 'picture_description', 'text': '그림 속 요소를 많이 말하셨어요.'},
        {'task_type': 'semantic_fluency', 'text': '동물 이름을 여러 개 말하셨어요.'},
      ],
      'drawing_note': '둥근 테두리를 잘 그리셨어요. 숫자 간격을 고르게 해 보세요.',
      'speech_notes': [
        {'task_type': 'semantic_fluency', 'text': '쉬지 않고 이어서 떠올리셨어요.'},
      ],
    });
    final pages = guidelinePages(result);
    Future<void> show(Widget page) => tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: page)),
      ),
    );
    String cardText(String id) {
      final card = tester.widget<GuideCard>(
        find.byKey(ValueKey('guide_task_$id')),
      );
      return card.text;
    }

    // 첫 쪽은 종합 설명, 그다음 검사 카드 쪽들, 마지막 '이렇게 해 보세요'.
    // 그림 이야기가 붙은 시계 카드는 한 쪽에 혼자, 짧은 그림 설명 카드와 말하기 판단이
    // 붙은 동물 이름 카드는 각자 무게대로 나뉜다.
    final seen = <List<String>>[];
    for (final page in pages.skip(1).take(pages.length - 2)) {
      await show(page);
      seen.add([
        for (final e in find.byType(GuideCard).evaluate())
          ((e.widget.key! as ValueKey<String>).value).replaceFirst(
            'guide_task_',
            '',
          ),
      ]);
    }
    expect(seen, [
      ['clock_drawing'],
      ['picture_description'],
      ['semantic_fluency'],
    ]);
    await show(pages[1]);
    expect(
      cardText('clock_drawing'),
      '시계를 끝까지 그리셨어요.\n둥근 테두리를 잘 그리셨어요. 숫자 간격을 고르게 해 보세요.',
    );
    expect(findTextContaining('1 / 3'), findsOneWidget);
    await show(pages[3]);
    expect(
      cardText('semantic_fluency'),
      '동물 이름을 여러 개 말하셨어요.\n쉬지 않고 이어서 떠올리셨어요.',
    );
    expect(findText('말랑이가 본 그림'), findsNothing);
  });

  testWidgets('without extra notes two short task cards share a page', (
    tester,
  ) async {
    final result = _result({
      'task_notes': [
        {'task_type': 'clock_drawing', 'text': '시계를 끝까지 그리셨어요.'},
        {'task_type': 'picture_description', 'text': '그림 속 요소를 많이 말하셨어요.'},
        {'task_type': 'semantic_fluency', 'text': '동물 이름을 여러 개 말하셨어요.'},
      ],
    });
    final pages = guidelinePages(result);
    expect(pages, hasLength(4)); // 종합 + 카드 2쪽(2장·1장) + 이렇게 해 보세요
  });
}
