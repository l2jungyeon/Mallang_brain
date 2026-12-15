// 화면 점검 도구: 실제 글꼴(Pretendard)로 앱의 주요 화면을 휴대폰 크기에서 그려
// PNG 로 저장하고, 화면마다 '한 화면 맞춤'(ScaleToFit) 배율을 적어 둔다.
// 기본 `flutter test`(test/)에는 포함되지 않는다. 같은 길을 지나며 배율·자리를
// 검사하는 시험은 test/ui_consistency_test.dart.
//
// 실행: flutter test tool/screens/screen_tour_test.dart
// 결과: build/screen_tour/<번호>_<화면>.png, build/screen_tour/scales.txt
//   (다른 폴더: SCREEN_TOUR_OUT=<폴더>)
// 기기: 1080×2340 px, 3배(360×780 dp), 상태 표시줄 30 dp · 아래 버튼줄 48 dp,
//   글자 크기 1.0 — 실기기 캡처(2026-11-30)와 같은 조건.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app_config.dart' show showDevInfo;
import 'package:mallang_brain/features/screening/domain/models.dart';

import '../../test/cdt_test_support.dart';
import '../../test/screen_walk_support.dart';
import '../../test/text_finder.dart';
import '../../test/widget_test.dart' as flow;

/// 실제 모델 결과 모양(합성 값): 시계 점수·그림 이야기·말하기 판단·MCI 2단계.
/// 결과 화면 쪽마다 글 양이 실제와 비슷할 때 한 화면에 들어가는지 본다.
class _ModelLikeModule extends flow.ExpandedResultModule {
  @override
  Future<ScreeningResult> getStatus(String id) async {
    final json = jsonDecode(
      File('assets/mock/screening_completed.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    json['analysis_mode'] = 'mixed';
    for (final row in json['task_results'] as List) {
      if (row['task_type'] == 'clock_drawing') {
        row.addAll({
          'analysis_mode': 'model',
          'status': 'succeeded',
          'scoring_system': 'nhats_cdt_0_5',
          'raw_score': 3,
          'max_score': 5,
          'model_version': 'cdt_vit_coral_ens10',
          'quality_flags': <String>[],
        });
      }
    }
    (json['guideline'] as Map<String, dynamic>)
      ..['mci_level'] = 2
      ..['mci_reason'] = '시계 그림과 동물 이름 말하기에서 연습하면 좋을 신호가 보였어요.'
      ..['drawing_note'] =
          '둥근 테두리 안에 숫자를 모두 넣어 주셨어요. 바늘도 두 개 그려 주셨네요. 다시 그린다면 숫자 간격을 고르게 해 보세요.'
      ..['next_steps'] = [
        '하루 10분씩 산책하며 본 것을 떠올려 보세요.',
        '앱의 인지 건강 프로그램을 이어서 해 보세요.',
      ];
    return ScreeningResult.fromJson(
      json,
      expectedTasks: ScreeningTaskType.values,
    );
  }
}

final _out = Platform.environment['SCREEN_TOUR_OUT'] ?? 'build/screen_tour';
final _log = StringBuffer();
var _shot = 0;

/// 지금 화면을 저장하고 보이는 ScaleToFit 배율을 적는다.
ScreenVisit _shooter(WidgetTester tester) => (name) async {
  _shot++;
  final id = '${_shot.toString().padLeft(2, '0')}_$name';
  final line =
      '$id  배율 ${visibleScales().map((s) => s.toStringAsFixed(3)).join(', ')}';
  _log.writeln(line);
  // ignore: avoid_print
  print(line);
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    // 뿌리 층은 물리 픽셀 좌표(배율이 이미 들어 있음).
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('$_out/$id.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
};

void main() {
  setUpAll(() async {
    flow.cdtPng = await samplePng();
    await loadAppFonts();
  });
  tearDownAll(() {
    File('$_out/scales.txt')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(_log.toString());
  });

  testWidgets('홈 · 검사 안내 · 동의(서버 모드)', (tester) async {
    phoneView(tester);
    await walkConsent(tester, _shooter(tester));
  });

  testWidgets('결과(실제 모델 모양)', (tester) async {
    phoneView(tester);
    // release(APK)처럼 개발 정보 줄을 숨긴다.
    showDevInfo = false;
    addTearDown(() => showDevInfo = true);
    final shot = _shooter(tester);
    await flow.completeFlow(tester, module: _ModelLikeModule());
    for (var page = 1; page <= 12; page++) {
      await shot('model_result_$page');
      final next = find.widgetWithText(FilledButton, '다음');
      if (next.evaluate().isEmpty ||
          tester.widget<FilledButton>(next.first).onPressed == null) {
        break;
      }
      await tester.tap(next.first);
      await tester.pumpAndSettle();
    }
    expect(findText('다음'), findsNothing);
  });

  testWidgets('검사 흐름 · 결과 · 프로그램(체험 모드)', (tester) async {
    phoneView(tester);
    await walkFlow(tester, _shooter(tester));
    expect(tester.takeException(), isNull);
  });
}
