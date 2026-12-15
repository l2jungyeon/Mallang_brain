import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/app.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';

import 'text_finder.dart';

const _tmt = TmtBInput(
  elapsedMs: 55000,
  commissionErrors: 0,
  omissionErrors: 0,
  timedOut: false,
);
const _timeout = TmtBInput(
  elapsedMs: 300000,
  commissionErrors: 0,
  omissionErrors: 2,
  timedOut: true,
);
const _recall = RecallInput(0, 0);
const _tmtTask = TaskResult(
  ScreeningTaskType.trailMakingB,
  null,
  TaskStatus.notEvaluated,
  null,
  null,
);
const _recallTask = TaskResult(
  ScreeningTaskType.delayedRecall,
  null,
  TaskStatus.notEvaluated,
  null,
  null,
);
const _positiveText = '이번 선별검사 결과, 인지기능에 대한 추가 상담과 검사를 권해요.';
const _negativeText = '이번 선별검사에서는 인지기능이 양호한 것으로 나타났어요.';

Q5Result _success(bool positive) => Q5Result.fromJson({
  'status': 'ok',
  'task': 'CN_vs_MCI',
  'positive_class': 'MCI',
  'threshold_mode': 'selected',
  'positive': positive,
});

Q5Result _unavailable(String reason) =>
    Q5Result.fromJson({'status': 'not_evaluated', 'reason': reason});

final _failure = Q5Result.fromJson({
  'status': 'failed',
  'reason': 'adapter_error',
});

Widget _page(Widget child) => MaterialApp(
  home: Scaffold(body: FitColumn(children: [child])),
);

void _expectBadge(
  WidgetTester tester,
  String text,
  Tone tone,
  IconData icon, {
  String? detail,
}) {
  final badge = find.ancestor(
    of: findText(text),
    matching: find.byType(StatusBadge),
  );
  final widget = tester.widget<StatusBadge>(badge);
  expect(widget.tone, tone);
  expect(widget.icon, icon);
  expect(widget.detail, detail);
}

void main() {
  for (final positive in [true, false]) {
    testWidgets('early TMT result is reference only ($positive)', (
      tester,
    ) async {
      const notice = '선 잇기를 요청에 따라 일찍 마쳤어요.\n끝까지 하지 않아 결과는 참고용이에요.';
      final result = Q5Result.fromJson({
        'status': 'ok',
        'positive': positive,
        'tmt_b_status': 'early_terminated',
      });
      expect(result.referenceOnly, isTrue);
      expect(result.followUpSuggested, isNull);
      expect(result.positive, positive);
      await tester.pumpWidget(
        _page(
          PairedResultCard(
            tmt: const TmtBInput.earlyTerminated(
              elapsedMs: 82000,
              commissionErrors: 7,
              omissionErrors: 16,
            ),
            recall: _recall,
            result: result,
          ),
        ),
      );
      expect(findText(notice), findsOneWidget);
      expect(findText('실제 수행시간'), findsOneWidget);
      expect(findText('1분 22초'), findsOneWidget);
      expect(findText('7번'), findsOneWidget);
      expect(findText('16개'), findsOneWidget);
      expect(findText('통합 분석에는 최대 시간 점수인 300초를 적용했어요.'), findsOneWidget);
      expect(findText(_positiveText), findsNothing);
      expect(findText(_negativeText), findsNothing);

      for (final tmt in [_tmt, _timeout]) {
        await tester.pumpWidget(
          _page(
            PairedResultCard(
              tmt: tmt,
              recall: _recall,
              result: _success(positive),
            ),
          ),
        );
        expect(findText(notice), findsNothing);
        expect(
          findText(positive ? _positiveText : _negativeText),
          findsOneWidget,
        );
      }
    });
  }

  for (final positive in [true, false]) {
    testWidgets('Q5 success uses the CDT badge for both rows ($positive)', (
      tester,
    ) async {
      const cdt = TaskResult(
        ScreeningTaskType.clockDrawing,
        null,
        TaskStatus.succeeded,
        0,
        5,
        analysisMode: 'model',
        scoringSystem: 'nhats_cdt_0_5',
      );
      final q5 = _success(positive);
      await tester.pumpWidget(
        _page(
          Column(
            children: [
              const TaskResultBadge(task: cdt),
              TaskResultBadge(
                task: _tmtTask,
                tmt: _tmt,
                recall: _recall,
                q5: q5,
              ),
              TaskResultBadge(
                task: _recallTask,
                tmt: _tmt,
                recall: _recall,
                q5: q5,
              ),
            ],
          ),
        ),
      );
      const icon = Icons.check_circle_outline_rounded;
      _expectBadge(
        tester,
        '시계 그리기 · 분석 완료',
        Tone.success,
        icon,
        detail: '점수 0 / 5점',
      );
      _expectBadge(
        tester,
        '선 잇기 · 분석 완료',
        Tone.success,
        icon,
        detail: '55초 · 순서 실수 0번',
      );
      _expectBadge(
        tester,
        '단어 회상 · 분석 완료',
        Tone.success,
        icon,
        detail: '바로 0개 · 나중에 0개 (10개 중)',
      );
      final text = tester.widget<Text>(findText('단어 회상 · 분석 완료'));
      expect(text.style!.color, const Color(0xff157a65));
      final badge = find.ancestor(
        of: findText('단어 회상 · 분석 완료'),
        matching: find.byType(StatusBadge),
      );
      final badgeIcon = tester.widget<Icon>(
        find.descendant(of: badge, matching: find.byIcon(icon)),
      );
      expect(badgeIcon.color, const Color(0xff157a65));
      final background = tester.widget<DecoratedBox>(
        find.descendant(of: badge, matching: find.byType(DecoratedBox)),
      );
      expect(
        (background.decoration as BoxDecoration).color,
        const Color(0xffe2f5ef),
      );
      expect(_tmtTask.status, TaskStatus.notEvaluated);
      expect(_recallTask.status, TaskStatus.notEvaluated);

      await tester.pumpWidget(
        _page(PairedResultCard(tmt: _tmt, recall: _recall, result: q5)),
      );
      final titleIcon = tester.widget<Icon>(
        find.byIcon(Icons.timeline_rounded),
      );
      expect(titleIcon.color, AppColors.primaryDeep);
      expect(
        findText(positive ? _positiveText : _negativeText),
        findsOneWidget,
      );
      expect(findText(positive ? _negativeText : _positiveText), findsNothing);
      expect(findText('0 / 10'), findsNWidgets(2));
      expect(findText('0번'), findsOneWidget);
      expect(findText('0개'), findsOneWidget);
    });
  }

  testWidgets(
    'a timed-out trail can be analyzed and keeps both timeout labels',
    (tester) async {
      final q5 = _success(false);
      await tester.pumpWidget(
        _page(
          Column(
            children: [
              TaskResultBadge(
                task: _tmtTask,
                tmt: _timeout,
                recall: _recall,
                q5: q5,
              ),
              PairedResultCard(tmt: _timeout, recall: _recall, result: q5),
            ],
          ),
        ),
      );
      _expectBadge(
        tester,
        '선 잇기 · 분석 완료',
        Tone.success,
        Icons.check_circle_outline_rounded,
        detail: '5분 안에 다 잇지 못했어요 · 순서 실수 0번',
      );
      expect(findText('시간 초과'), findsOneWidget);
    },
  );

  testWidgets(
    'unavailable Q5 states retain measured values without a recommendation',
    (tester) async {
      final cases = [
        (
          _unavailable('missing_task'),
          '측정 완료 · 통합 분석 미완료',
          Tone.info,
          Icons.info_outline_rounded,
          '미평가 · 선 잇기와 회상을 모두 마쳐야 해요.',
        ),
        (
          _unavailable('disabled'),
          '측정 완료 · 통합 분석 미실시',
          Tone.info,
          Icons.info_outline_rounded,
          '미평가 · 이번 검사에서는 두 검사를 함께 분석하지 않았어요.',
        ),
        (
          null,
          '측정 완료 · 통합 분석 결과 없음',
          Tone.info,
          Icons.info_outline_rounded,
          '미평가 · 통합 분석 결과가 없어요.',
        ),
        (
          _unavailable('missing_required_field'),
          '평가 불가 · 데이터 부족',
          Tone.warning,
          Icons.report_gmailerrorred_rounded,
          '미평가 · 통합 분석에 필요한 측정값이 부족해요.',
        ),
        (
          _failure,
          '통합 분석 실패',
          Tone.alert,
          Icons.error_outline_rounded,
          '미평가 · 통합 분석에 오류가 발생했어요.',
        ),
      ];
      for (final (q5, label, tone, icon, cardMessage) in cases) {
        await tester.pumpWidget(
          _page(
            Column(
              children: [
                TaskResultBadge(
                  task: _tmtTask,
                  tmt: _tmt,
                  recall: _recall,
                  q5: q5,
                ),
                TaskResultBadge(
                  task: _recallTask,
                  tmt: _tmt,
                  recall: _recall,
                  q5: q5,
                ),
                PairedResultCard(tmt: _tmt, recall: _recall, result: q5),
              ],
            ),
          ),
        );
        _expectBadge(
          tester,
          '선 잇기 · $label',
          tone,
          icon,
          detail: '55초 · 순서 실수 0번',
        );
        _expectBadge(
          tester,
          '단어 회상 · $label',
          tone,
          icon,
          detail: '바로 0개 · 나중에 0개 (10개 중)',
        );
        expect(findText(cardMessage), findsOneWidget);
        expect(findText(_positiveText), findsNothing);
        expect(findText(_negativeText), findsNothing);
      }
    },
  );

  for (final didTmt in [true, false]) {
    testWidgets('one measured task and one skip (didTmt: $didTmt)', (
      tester,
    ) async {
      final skipped = TaskResult(
        didTmt ? _recallTask.type : _tmtTask.type,
        null,
        TaskStatus.skipped,
        null,
        null,
      );
      final tmt = didTmt ? _tmt : null;
      final recall = didTmt ? null : _recall;
      final q5 = _success(true);
      await tester.pumpWidget(
        _page(
          Column(
            children: [
              TaskResultBadge(
                task: didTmt ? _tmtTask : _recallTask,
                tmt: tmt,
                recall: recall,
                q5: q5,
              ),
              TaskResultBadge(task: skipped, tmt: tmt, recall: recall, q5: q5),
              PairedResultCard(tmt: tmt, recall: recall, result: q5),
            ],
          ),
        ),
      );
      final (measuredName, skippedName) = didTmt
          ? ('선 잇기', '단어 회상')
          : ('단어 회상', '선 잇기');
      _expectBadge(
        tester,
        '$measuredName · 측정 완료 · 통합 분석 미완료',
        Tone.info,
        Icons.info_outline_rounded,
        detail: didTmt ? '55초 · 순서 실수 0번' : '바로 0개 · 나중에 0개 (10개 중)',
      );
      _expectBadge(
        tester,
        '$skippedName · 미실시',
        Tone.neutral,
        Icons.remove_circle_outline_rounded,
      );
      expect(findText(didTmt ? '단어 회상 검사' : '선 잇기 검사'), findsNothing);
      expect(findText(_positiveText), findsNothing);
    });
  }

  testWidgets('other tasks keep their existing state designs', (tester) async {
    await tester.pumpWidget(
      _page(
        const Column(
          children: [
            TaskResultBadge(
              task: TaskResult(
                ScreeningTaskType.clockDrawing,
                null,
                TaskStatus.insufficientData,
                null,
                null,
                qualityFlags: ['motor_check_failed'],
                analysisMode: 'model',
              ),
            ),
            TaskResultBadge(
              task: TaskResult(
                ScreeningTaskType.pictureDescription,
                null,
                TaskStatus.insufficientData,
                null,
                null,
                analysisMode: 'model',
              ),
            ),
            TaskResultBadge(
              task: TaskResult(
                ScreeningTaskType.semanticFluency,
                null,
                TaskStatus.succeeded,
                0,
                1,
                analysisMode: 'model',
              ),
            ),
          ],
        ),
      ),
    );
    _expectBadge(
      tester,
      '시계 그리기 · 판정 보류 · 화면 조작이 어려움',
      Tone.warning,
      Icons.report_gmailerrorred_rounded,
    );
    _expectBadge(
      tester,
      '그림 설명 · 평가 불가 · 데이터 부족',
      Tone.warning,
      Icons.report_gmailerrorred_rounded,
    );
    _expectBadge(
      tester,
      '동물 이름 말하기 · 분석 완료',
      Tone.success,
      Icons.check_circle_outline_rounded,
    );
  });

  for (final (size, textScale) in [
    (const Size(430, 740), 1.0),
    (const Size(320, 568), 1.3),
  ]) {
    testWidgets('measurement groups fit $size at text scale $textScale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(
            body: FitColumn(
              children: [
                PairedResultCard(tmt: _timeout, recall: _recall, result: null),
              ],
            ),
          ),
        ),
      );
      final tmtHeading = tester.getTopLeft(findText('선 잇기 검사'));
      final recallHeading = tester.getTopLeft(findText('단어 회상 검사'));
      if (textScale == 1) {
        expect(tmtHeading.dy, closeTo(recallHeading.dy, 0.5));
        expect(tmtHeading.dx, lessThan(recallHeading.dx));
      } else {
        // 낮은 화면에서 FitColumn(ScaleToFit)이 줄일 때는 더 넓게 배치한 뒤 줄여
        // 두 묶음이 나란히 놓일 수 있다(위아래로 쌓아 줄일 때보다 글자가 작아지지
        // 않는다, 2026-11-25). 두 제목이 화면 안에 있으면 된다.
        for (final heading in [tmtHeading, recallHeading]) {
          expect((Offset.zero & size).contains(heading), isTrue);
        }
      }
      for (final tile in tester.widgetList<ValueTile>(find.byType(ValueTile))) {
        final label = tester.getRect(findText(tile.label));
        expect((Offset.zero & size).contains(label.topLeft), isTrue);
        expect(label.right, lessThanOrEqualTo(size.width));
        expect(label.bottom, lessThanOrEqualTo(size.height));
      }
      expect(findText('0 / 10'), findsNWidgets(2));
      expect(findText('시간 초과'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
