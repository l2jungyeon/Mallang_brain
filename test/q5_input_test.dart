import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/copy.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';
import 'package:mallang_brain/features/screening/presentation/q5_input_view.dart';

import 'plan_test_support.dart';
import 'text_finder.dart';

void main() {
  test('recall counts unique exact matches and accepts measured zero', () {
    expect(countDemoRecallWords('사과, 바다\n사과. 없는단어'), 2);
    expect(countDemoRecallWords(''), 0);
    expect(countDemoRecallWords('사과바다'), 0);
    expect(demoRecallWords.toSet().length, 10);
  });

  test(
    'paired result copy keeps unavailable reasons separate from a decision',
    () {
      const reasons = {
        'disabled': '미평가 · 이번 검사에서는 두 검사를 함께 분석하지 않았어요.',
        'missing_task': '미평가 · 선 잇기와 회상을 모두 마쳐야 해요.',
        'missing_required_field': '미평가 · 통합 분석에 필요한 측정값이 부족해요.',
        'tmt_b_aborted': '미평가 · 선 잇기를 도중에 중단했어요.',
        'recall_aborted': '미평가 · 회상을 도중에 중단했어요.',
        'session_expired': '미평가 · 연결 시간이 끝났어요.\n새 검사를 시작해 주세요.',
      };
      for (final entry in reasons.entries) {
        final result = Q5Result.fromJson({
          'status': 'not_evaluated',
          'reason': entry.key,
          'positive': true,
        });
        expect(result.reason, entry.key);
        expect(result.followUpSuggested, isNull);
        expect(
          pairedResultText(result, didTmt: true, didRecall: true),
          entry.value,
        );
      }
      final failure = Q5Result.fromJson({
        'status': 'failed',
        'reason': 'adapter_error',
      });
      expect(
        pairedResultText(failure, didTmt: true, didRecall: true),
        startsWith('미평가 · 통합 분석에 오류'),
      );
      final success = Q5Result.fromJson({'status': 'ok', 'positive': false});
      expect(
        pairedResultText(success, didTmt: true, didRecall: true),
        '이번 선별검사에서는 인지기능이 양호한 것으로 나타났어요.',
      );
    },
  );

  for (final decision in ['confirm', 'continue', 'dismiss', 'timeout']) {
    testWidgets('TMT early termination confirmation: $decision', (
      tester,
    ) async {
      final clock = FakePlanClock();
      final submissions = <TmtBInput>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 500,
                child: TmtBInputView(clock: clock, onSubmit: submissions.add),
              ),
            ),
          ),
        ),
      );
      final earlyButton = find.widgetWithText(OutlinedButton, '조기 종료');
      expect(earlyButton, findsNothing);
      await tester.tap(findText('선 잇기 시작'));
      await tester.pump();

      Future<void> choose(String label) async {
        await tester.tap(find.widgetWithText(OutlinedButton, label));
        await tester.pump();
      }

      for (var n = 0; n < 4; n++) {
        await choose('가');
      }
      expect(earlyButton, findsNothing);
      await choose('가');
      expect(earlyButton, findsOneWidget);
      expect(submissions, isEmpty);
      final errorCount = decision == 'continue' ? 5 : 7;
      for (var n = 5; n < errorCount; n++) {
        await choose('가');
        expect(earlyButton, findsOneWidget);
      }
      for (final label in demoTmtLabels.take(9)) {
        await choose(label);
      }
      expect(findText('연결 9 / 25'), findsOneWidget);
      expect(
        tester.getTopLeft(earlyButton).dy,
        greaterThan(
          tester.getBottomRight(find.widgetWithText(OutlinedButton, '13')).dy,
        ),
      );
      await tester.tap(earlyButton);
      await tester.pumpAndSettle();
      expect(findText('검사를 여기서 마칠까요?'), findsOneWidget);
      expect(findText('지금까지 진행한 내용은 기록되며, 검사 결과는 참고용으로 제공돼요.'), findsOneWidget);

      clock.value = 82000;
      if (decision == 'confirm') {
        await tester.tap(find.widgetWithText(FilledButton, '검사 종료하기'));
      } else if (decision == 'continue') {
        await tester.tap(find.widgetWithText(TextButton, '계속 진행하기'));
      } else if (decision == 'dismiss') {
        await tester.binding.handlePopRoute();
      } else {
        clock.value = demoTmtTimeLimit.inMilliseconds;
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      if (decision == 'continue' || decision == 'dismiss') {
        expect(submissions, isEmpty);
        expect(findText('연결 9 / 25'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        expect(findText('남은 시간 3:38'), findsOneWidget);
        for (final label in demoTmtLabels.skip(9)) {
          await choose(label);
        }
      } else {
        await choose(demoTmtLabels[9]);
        await tester.tap(earlyButton);
        await tester.pumpAndSettle();
      }
      expect(submissions.single.toJson(), {
        'tmt_b_status': switch (decision) {
          'confirm' => 'early_terminated',
          'timeout' => 'timed_out',
          _ => 'completed',
        },
        'tmt_b_elapsed_ms': switch (decision) {
          'confirm' || 'timeout' => 300000,
          _ => 82000,
        },
        if (decision == 'confirm') 'tmt_b_actual_elapsed_ms': 82000,
        'tmt_b_commission_errors': errorCount,
        'tmt_b_omission_errors': decision == 'confirm' || decision == 'timeout'
            ? 16
            : 0,
      });
    });
  }

  for (final timedOut in [false, true]) {
    testWidgets('TMT records errors and omissions (timedOut: $timedOut)', (
      tester,
    ) async {
      final clock = FakePlanClock();
      final submissions = <TmtBInput>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 560,
              child: TmtBInputView(clock: clock, onSubmit: submissions.add),
            ),
          ),
        ),
      );
      await tester.tap(findText('선 잇기 시작'));
      await tester.pump();
      await tester.tap(findText('가'));
      await tester.pump();
      expect(findText('순서를 확인하고 다음 항목을 눌러 주세요.'), findsOneWidget);
      final labels = timedOut ? demoTmtLabels.take(2) : demoTmtLabels;
      for (final label in labels) {
        clock.value += 1000;
        await tester.tap(find.widgetWithText(OutlinedButton, label));
        await tester.pump();
      }
      if (timedOut) {
        clock.value = demoTmtTimeLimit.inMilliseconds;
        await tester.pump(const Duration(seconds: 1));
      }
      expect(submissions.single.toJson(), {
        'tmt_b_status': timedOut ? 'timed_out' : 'completed',
        'tmt_b_elapsed_ms': timedOut ? 300000 : 25000,
        'tmt_b_commission_errors': 1,
        'tmt_b_omission_errors': timedOut ? 23 : 0,
      });
      await tester.pumpWidget(const SizedBox());
    });
  }
}
