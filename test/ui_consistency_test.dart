// UI 통일(2026-11-30 사용자 요청): 화면마다 글자 크기·간격이 같고, 체크·안내
// 문구·버튼이 나타나도 화면이 줄거나 움직이지 않는지 실제 글꼴·실기기 크기로 본다.
//
// 보고된 문제
// - 동의에 체크하면 화면 전체 배율이 바뀌어 글씨가 커졌다 작아졌다 했다.
// - 선 잇기에서 실수 5번째에 조기 종료 안내가 뜨면 판이 작아졌다.
// - 화면마다 '한 화면 맞춤' 배율이 0.70~1.25배로 달라 같은 글씨가 다르게 보였다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/presentation/audio_input_view.dart';

import 'cdt_test_support.dart';
import 'screen_walk_support.dart';
import 'widget_test.dart' as flow;

class _Seen {
  _Seen(this.scales, this.rects);
  final List<double> scales;
  final Map<String, Rect> rects;
}

Rect? _rect(WidgetTester tester, Finder finder) {
  final hits = finder.hitTestable().evaluate();
  return hits.isEmpty ? null : tester.getRect(finder.hitTestable().first);
}

ScreenVisit _recorder(WidgetTester tester, Map<String, _Seen> seen) =>
    (name) async {
      final rects = <String, Rect>{};
      void keep(String key, Finder finder) {
        final rect = _rect(tester, finder);
        if (rect != null) rects[key] = rect;
      }

      keep('start', find.widgetWithText(FilledButton, '검사 시작하기'));
      keep('tmt_cell', find.widgetWithText(OutlinedButton, '자'));
      keep('picture', find.byType(DemoParkScene));
      keep('practice_canvas', find.byKey(const Key('cdt_practice_canvas')));
      keep('cdt_canvas', find.byKey(const Key('cdt_canvas')));
      if (find
          .byKey(const ValueKey('preview_choice_0'))
          .evaluate()
          .isNotEmpty) {
        keep('stimulus', find.byType(Card));
      }
      seen[name] = _Seen(visibleScales(), rects);
    };

void main() {
  setUpAll(() async {
    flow.cdtPng = await samplePng();
    await loadAppFonts();
  });

  void expectFullSize(
    Map<String, _Seen> seen, {
    Set<String> except = const {},
  }) {
    for (final MapEntry(key: name, value: s) in seen.entries) {
      if (except.contains(name)) continue;
      for (final scale in s.scales) {
        expect(
          scale,
          closeTo(1, 0.001),
          reason: '$name: 360×780 폰에서 배율 1.0 이어야 다른 화면과 글자 크기가 같다',
        );
      }
    }
  }

  testWidgets('home, guide and consent: same size, checking moves nothing', (
    tester,
  ) async {
    phoneView(tester);
    final seen = <String, _Seen>{};
    await walkConsent(tester, _recorder(tester, seen));
    expectFullSize(seen);
    final before = seen['consent_unchecked']!, after = seen['consent_checked']!;
    expect(after.scales, before.scales);
    expect(after.rects['start'], before.rects['start']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'whole flow at full size; TMT notice, recording and activity notices '
    'do not shrink the board, picture or stimulus',
    (tester) async {
      phoneView(tester);
      final seen = <String, _Seen>{};
      await walkFlow(tester, _recorder(tester, seen));
      // 프로그램 첫 화면은 debug 빌드에만 있는 개발용 버튼 두 줄 때문에 시험에서만
      // 좁다(release APK 에는 없다).
      expectFullSize(seen, except: {'program_home'});

      final board = seen['tmt_board']!.rects['tmt_cell'];
      expect(board, isNotNull);
      expect(seen['tmt_wrong_once']!.rects['tmt_cell'], board);
      expect(seen['tmt_early_stop_offer']!.rects['tmt_cell'], board);

      // 시계 그림판은 화면 가장자리 4dp 까지(360 − 4×2 = 352), 높이가 모자라면 높이에
      // 맞춘 정사각형. 그림 설명의 그림은 본문 폭(360 − 20×2)을 다 쓴다(2026-11-30).
      final practice = seen['cdt_practice']!.rects['practice_canvas']!;
      expect(practice.width, closeTo(360 - 2 * 4, 1));
      expect(practice.height, closeTo(practice.width, 0.5));
      final clock = seen['cdt']!.rects['cdt_canvas']!;
      expect(clock.width, greaterThanOrEqualTo(320 - 0.5));
      expect(clock.height, closeTo(clock.width, 0.5));
      expect(
        seen['picture']!.rects['picture']!.width,
        closeTo(360 - 2 * 20, 0.5),
      );
      final picture = seen['picture']!.rects['picture'];
      expect(picture, isNotNull);
      expect(seen['picture_recording']!.rects['picture'], picture);
      expect(seen['picture_stopped']!.rects['picture'], picture);

      var compared = 0;
      for (var n = 1; n <= 6; n++) {
        final active = seen['activity_${n}_active']?.rects['stimulus'];
        final answered = seen['activity_${n}_answered']?.rects['stimulus'];
        if (active == null || answered == null) continue;
        expect(answered, active, reason: '활동 $n: 안내가 떠도 그림 칸은 그대로');
        compared++;
      }
      expect(compared, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
}
