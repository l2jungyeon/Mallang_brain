// 앱 아이콘 생성기: 홈 화면 HeroPanel 의 말랑이(보라 그라데이션 + happy 표정)를
// Android 런처 아이콘 PNG 로 그린다. 기본 `flutter test`(test/)에는 포함되지 않는다.
//
// 다시 만들기: flutter test tool/app_icon/render_app_icon_test.dart
//
// 만드는 것 (android/app/src/main/res):
// - mipmap-*/ic_launcher.png             48dp 일반 아이콘(Android 7 이하)
// - mipmap-*/ic_launcher_background.png  108dp 적응형 배경(Android 8+)
// - mipmap-*/ic_launcher_foreground.png  108dp 적응형 앞면(말랑이, 66dp 안전 영역 안)
// 적응형 아이콘 연결은 mipmap-anydpi-v26/ic_launcher.xml.
//
// iOS (ios/Runner/Assets.xcassets/AppIcon.appiconset, Contents.json 의 크기 전부):
//   flutter test tool/app_icon/render_app_icon_test.dart --plain-name iOS
//   python3 -c "import glob,PIL.Image as I;[I.open(f).convert('RGB').save(f) for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png')]"
//   (App Store 는 투명 채널이 있는 아이콘을 거절 → 두 번째 줄로 RGB 로 바꾼다. 모서리는 iOS 가 둥글게 자른다.)
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';

const _res = 'android/app/src/main/res';
const _iosIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

/// 적응형 아이콘 전체 캔버스(dp)와 런처가 보여 주는 가운데 영역(dp).
const _canvas = 108.0;
const _viewport = 72.0;
const _legacy = 48.0;

/// 말랑이 크기: 몸(뇌)과 그림자가 지름 66dp 안전 원 안에 들어가는 크기.
const _mascot = 72.0;

/// HeroPanel 과 같은 그라데이션.
const _gradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff7b5cff), Color(0xff9a7bff), Color(0xffc3a9ff)],
);

Widget _bubble(double size, double opacity) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: Colors.white.withValues(alpha: opacity),
  ),
);

Widget _background() => SizedBox.square(
  dimension: _canvas,
  child: DecoratedBox(
    decoration: const BoxDecoration(gradient: _gradient),
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(right: 4, top: 4, child: _bubble(52, 0.14)),
        Positioned(left: 8, bottom: 6, child: _bubble(40, 0.12)),
      ],
    ),
  ),
);

/// 말랑이 그림(100 단위)의 내용 중심은 (50, 54) — 캔버스 가운데에 맞춘다.
Widget _foreground() => const SizedBox.square(
  dimension: _canvas,
  child: Stack(
    children: [
      Positioned(
        left: (_canvas - _mascot) / 2,
        top: _canvas / 2 - _mascot * 0.54,
        child: MalangMascot(size: _mascot, mood: MascotMood.happy),
      ),
    ],
  ),
);

/// 일반 아이콘: 적응형 두 층을 겹쳐 가운데 72dp 를 둥근 사각형으로 자른다.
Widget _legacyIcon() => SizedBox.square(
  dimension: _viewport,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(_viewport * 0.22),
    child: OverflowBox(
      minWidth: _canvas,
      maxWidth: _canvas,
      minHeight: _canvas,
      maxHeight: _canvas,
      child: Stack(children: [_background(), _foreground()]),
    ),
  ),
);

/// iOS 아이콘: 같은 두 층의 가운데 72dp 를 정사각형 그대로(둥근 모서리는 iOS 가 자름).
Widget _iosIcon() => SizedBox.square(
  dimension: _viewport,
  child: ClipRect(
    child: OverflowBox(
      minWidth: _canvas,
      maxWidth: _canvas,
      minHeight: _canvas,
      maxHeight: _canvas,
      child: Stack(children: [_background(), _foreground()]),
    ),
  ),
);

Future<void> _render(
  WidgetTester tester,
  Widget child,
  double logical,
  Map<String, int> outputs,
) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(key: key, child: child),
      ),
    ),
  );
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    for (final MapEntry(key: path, value: px) in outputs.entries) {
      final image = await boundary.toImage(pixelRatio: px / logical);
      expect(image.width, px);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File(path);
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(data!.buffer.asUint8List());
    }
  });
}

void main() {
  testWidgets('말랑이 앱 아이콘 PNG 생성', (tester) async {
    String out(String density, String name) =>
        '$_res/mipmap-$density/$name.png';

    await _render(tester, _background(), _canvas, {
      for (final MapEntry(key: d, value: s) in _densities.entries)
        out(d, 'ic_launcher_background'): (_canvas * s).round(),
    });
    await _render(tester, _foreground(), _canvas, {
      for (final MapEntry(key: d, value: s) in _densities.entries)
        out(d, 'ic_launcher_foreground'): (_canvas * s).round(),
    });
    final preview = Platform.environment['ICON_PREVIEW'];
    await _render(tester, _legacyIcon(), _viewport, {
      for (final MapEntry(key: d, value: s) in _densities.entries)
        out(d, 'ic_launcher'): (_legacy * s).round(),
      ?preview: 512,
    });
  });

  testWidgets('iOS 앱 아이콘 PNG 생성', (tester) async {
    final contents = jsonDecode(
      File('$_iosIcons/Contents.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final outputs = <String, int>{
      for (final image
          in (contents['images'] as List).cast<Map<String, dynamic>>())
        '$_iosIcons/${image['filename']}':
            (double.parse((image['size'] as String).split('x').first) *
                    int.parse((image['scale'] as String).replaceAll('x', '')))
                .round(),
    };
    await _render(tester, _iosIcon(), _viewport, outputs);
  });
}
