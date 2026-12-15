// 결과 첫 쪽의 MCI 선별 단계 가로 막대(2026-11-30 사용자 요청: 단계를 수평선으로
// 도식화). 지금 단계 표시가 맞는 칸 위에 있고, 단계가 바뀌거나 판단 중이어도
// 막대 크기·위치가 그대로인지, 첫 쪽이 한 화면(배율 1.0)에 들어가는지 본다.
import 'dart:convert';
import 'dart:io';

import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/presentation/mci_scale.dart';

import 'screen_walk_support.dart';
import 'text_finder.dart';

/// 실제 모델 결과 + LLM 단계 판정(없으면 판단 중).
ScreeningResult _modelResult(int? level) {
  final json = jsonDecode(
    File('assets/mock/screening_completed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  json['analysis_mode'] = 'mixed';
  final tasks = json['task_results'] as List;
  (tasks.first as Map<String, dynamic>)['analysis_mode'] = 'model';
  final guideline = json['guideline'] as Map<String, dynamic>;
  if (level == null) {
    json['guideline_status'] = 'pending';
    json['guideline'] = null;
  } else {
    guideline
      ..['mci_level'] = level
      ..['mci_reason'] = '시계 그림과 말하기 검사를 함께 보고 판단했어요.';
  }
  return ScreeningResult.fromJson(json);
}

/// 결과 첫 쪽과 같은 틀: 배너 + 한눈에 보기(남는 높이를 채움).
Widget _summaryPage(ScreeningResult result) => MaterialApp(
  theme: buildAppTheme(),
  home: FitPage(
    title: '검사 결과',
    body: FitColumn(
      children: [Grow(child: OverallSummary(result: result))],
    ),
    bottom: FilledButton(onPressed: () {}, child: const Text('다음')),
  ),
);

void main() {
  setUpAll(loadAppFonts);

  for (final level in [1, 2, 3]) {
    testWidgets('level $level: marker sits over its step', (tester) async {
      phoneView(tester);
      await tester.pumpWidget(_summaryPage(_modelResult(level)));
      await tester.pumpAndSettle();
      expect(find.byType(MciScale), findsOneWidget);
      expect(find.byKey(const ValueKey('mci_scale_marker')), findsOneWidget);
      final name = MciScale.steps[level - 1];
      final label = tester.getCenter(find.text(name.$2));
      final marker = tester.getCenter(
        find.byKey(const ValueKey('mci_scale_marker')),
      );
      // 화살표(▼)가 그 칸 이름 바로 위 가운데에 있다.
      expect((marker.dx - label.dx).abs(), lessThan(2));
      expect(marker.dy, lessThan(label.dy));
      expect(visibleScales().every((s) => (s - 1).abs() < 0.001), isTrue);
      await example(tester, 'mci_scale_level_$level');
    });
  }

  testWidgets('judging shows the empty scale in the same place', (
    tester,
  ) async {
    phoneView(tester);
    await tester.pumpWidget(_summaryPage(_modelResult(null)));
    await tester.pumpAndSettle();
    expect(find.byType(MciScale), findsOneWidget);
    expect(find.byKey(const ValueKey('mci_scale_marker')), findsNothing);
    final empty = tester.getSize(find.byType(MciScale));
    await tester.pumpWidget(_summaryPage(_modelResult(2)));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(MciScale)), empty);
  });

  testWidgets('demo results show the scale without a stage', (tester) async {
    phoneView(tester);
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    await tester.pumpWidget(_summaryPage(ScreeningResult.fromJson(json)));
    await tester.pumpAndSettle();
    // 표시 없는 막대와 안내만: 체험 결과로 단계를 지어내지 않는다.
    expect(find.byType(MciScale), findsOneWidget);
    expect(find.byKey(const ValueKey('mci_scale_marker')), findsNothing);
    expect(findText('체험 결과라 단계는 없어요.\n실제 검사에서는 단계가 나와요.'), findsOneWidget);
    expect(findText('체험용 예시 결과예요'), findsOneWidget);
    expect(visibleScales().every((s) => (s - 1).abs() < 0.001), isTrue);
  });
}

/// MCI_PREVIEW_OUT=<폴더> 를 주면 눈으로 볼 수 있게 PNG 로 남긴다.
Future<void> example(WidgetTester tester, String name) async {
  final out = Platform.environment['MCI_PREVIEW_OUT'];
  if (out == null) return;
  final view = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    File('$out/$name.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}
