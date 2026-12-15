// 홈 화면 아래 빈 공간 채우기(2026-11-30): FitColumn 의 Grow 자식이 남는 높이를
// 비율대로 나눠 갖고, 좁은 화면에서는 예전처럼 통째로 줄어드는지 확인한다.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/design.dart';

import 'cdt_test_support.dart';

Widget box(String key, double height) =>
    SizedBox(key: ValueKey(key), height: height);

Widget area(double height, List<Widget> children) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 400,
        height: height,
        child: FitColumn(children: children),
      ),
    ),
  ),
);

double drawnHeight(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key))).height;

late Uint8List png;

void main() {
  setUpAll(() async => png = await samplePng());

  testWidgets('Grow children share the leftover height after scaling', (
    tester,
  ) async {
    await tester.pumpWidget(
      area(600, [
        Grow(flex: 3, child: box('a', 100)),
        Grow(flex: 1, child: box('b', 100)),
        box('fixed', 40),
      ]),
    );
    // 내용 272(100+16+100+16+40)는 키우지 않고(배율 1.0, 2026-11-30 UI 통일)
    // 남는 높이를 Grow 자식이 나눠 600 을 다 채운다.
    final a = drawnHeight(tester, 'a'), b = drawnHeight(tester, 'b');
    expect(
      tester.getRect(find.byKey(const ValueKey('fixed'))).bottom,
      closeTo(600, 0.5),
    );
    expect(drawnHeight(tester, 'fixed'), closeTo(40, 0.5));
    // 늘어난 몫은 3:1 (각자 원래 높이 100 을 뺀 나머지).
    expect((a - 100) / (b - 100), closeTo(3, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('without Grow the column keeps its natural height', (
    tester,
  ) async {
    await tester.pumpWidget(area(600, [box('a', 100), box('b', 100)]));
    // 내용이 적어도 키우지 않는다: 화면마다 글자 크기가 같다.
    expect(drawnHeight(tester, 'a'), closeTo(100, 0.5));
    expect(
      tester.getRect(find.byKey(const ValueKey('b'))).bottom,
      closeTo(100 * 2 + 16, 0.5),
    );
  });

  testWidgets('a short area still shrinks Grow children to fit', (
    tester,
  ) async {
    await tester.pumpWidget(
      area(200, [Grow(child: box('a', 300)), box('b', 100)]),
    );
    // 416 → 200: 같은 비율로 줄고 늘어나지 않는다.
    expect(
      drawnHeight(tester, 'a') / drawnHeight(tester, 'b'),
      closeTo(3, 0.01),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('b'))).bottom,
      lessThanOrEqualTo(200.5),
    );
    expect(tester.takeException(), isNull);
  });

  Future<void> pumpHome(
    WidgetTester tester,
    Size size,
    double textScale,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: HomeScreen(cdtExporter: FakeCdtExporter(png)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('home: no play icon or unlock hint, cards reach the buttons', (
    tester,
  ) async {
    await pumpHome(tester, const Size(390, 844), 1);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    expect(find.textContaining('검사를 마친 뒤'), findsNothing);
    // 검사 전에는 잠긴 '인지 건강 프로그램' 버튼도 없다(11-30 오후).
    expect(find.text('인지 건강 프로그램'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    final card = tester.getRect(find.byType(SectionCard));
    final start = tester.getRect(find.byType(FilledButton));
    // 테스트 앱은 체험(Mock) 모드라 카드 아래에 체험 모드 안내가 한 줄 있다(서버
    // 연결 빌드에는 없음). 마지막 요소와 버튼 사이에는 FitPage 기본 간격(8)만 남는다.
    final note = tester.getRect(find.byType(InfoNote));
    expect(note.top, greaterThan(card.bottom));
    expect(start.top - note.bottom, closeTo(AppGap.s, 1));
    final hero = tester.getRect(find.byType(HeroPanel));
    expect(hero.height, greaterThan(card.height));
    // 늘어난 카드 안에서 글은 세로 가운데(위에 몰리지 않음).
    final text = tester.getRect(
      find
          .descendant(of: find.byType(HeroPanel), matching: find.byType(Column))
          .first,
    );
    expect(text.height, lessThan(hero.height * 0.8));
    expect((text.top - hero.top) - (hero.bottom - text.bottom), closeTo(0, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('home still fits a small phone with large text', (tester) async {
    await pumpHome(tester, const Size(320, 640), 2);
    final start = tester.getRect(find.byType(FilledButton));
    expect(
      tester.getRect(find.byType(SectionCard)).bottom,
      lessThanOrEqualTo(start.top),
    );
    expect(tester.takeException(), isNull);
  });
}
