// 두뇌 활동 2차 다듬기(2026-11-30 사용자 요청):
// - 단어 자유 회상: 기억할 단어 하 4·중 6·상 8개(예전 1·2·3개).
// - 보면서 모양 채우기: 이어진 모양 하 3×3 4칸·중 4×4 6칸·상 4×4 8칸(예전 1~3칸 점).
// - 그림 이름 떠올리기: 그림만 크게, 안내 보기는 위 상자 강조(그림 칸이 줄지 않음).
// - 단순 반응: 원이 중간 모양 없이 한 번에 보라로, 반응 속도는 ms.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/programs/adaptive_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_screen.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/programs/preview/training_visuals.dart';
import 'package:mallang_brain/features/programs/training_catalog.dart';

import 'adaptive_program_test.dart' show ProgramClock, activity;
import 'text_finder.dart';

bool _connected(Set<int> cells, int size) {
  final seen = {cells.first};
  final todo = [cells.first];
  while (todo.isNotEmpty) {
    final c = todo.removeLast();
    for (final n in [
      if (c % size > 0) c - 1,
      if (c % size < size - 1) c + 1,
      c - size,
      c + size,
    ]) {
      if (cells.contains(n) && seen.add(n)) todo.add(n);
    }
  }
  return seen.length == cells.length;
}

void main() {
  test('free recall asks for 4 · 6 · 8 different words by level', () {
    for (final level in [0, 1, 2]) {
      for (var seed = 0; seed < 24; seed++) {
        final t = const LocalProgramContentRepository().create(
          activity(PreviewKind.freeRecall),
          level,
          seed,
        );
        expect(t.learning, hasLength(freeRecallWordCounts[level]));
        expect(t.learning.toSet(), hasLength(t.learning.length));
        expect(t.studyConceptIds, hasLength(t.learning.length));
      }
    }
  });

  test('grid copy targets are joined shapes that grow with level', () {
    for (final level in [0, 1, 2]) {
      final (side, count) = gridCopyShapes[level];
      final shapes = <String>{};
      for (var seed = 0; seed < 24; seed++) {
        final t = TrainingCatalog.create(PreviewKind.gridCopy, level, seed)!;
        expect(t.matrixSize, side);
        expect(t.referenceCells.toSet(), hasLength(count));
        expect(
          t.referenceCells.every((i) => i >= 0 && i < side * side),
          isTrue,
        );
        expect(_connected(t.referenceCells.toSet(), side), isTrue);
        shapes.add(t.referenceCells.join(','));
      }
      expect(shapes.length, greaterThan(8)); // 매번 같은 모양이 아니다
    }
  });

  Future<void> start(
    WidgetTester tester,
    PreviewKind kind,
    List<PreviewTrial> trials, {
    ProgramClock? clock,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: QuizPreviewScreen(
          spec: activity(kind).spec,
          training: true,
          clock: clock,
          progress: (index: 2, total: 8),
          suppliedTrials: trials,
          protocol: const PreviewProtocol(
            limitGeneralResponses: false,
            responseMs: 12000,
          ),
        ),
      ),
    );
    await tester.tap(findText('활동 시작'));
    await tester.pump();
  }

  testWidgets(
    'picture naming: picture fills the card; help does not shrink it',
    (tester) async {
      await start(tester, PreviewKind.pictureNaming, [
        TrainingCatalog.create(PreviewKind.pictureNaming, 0, 3)!,
      ]);
      await tester.pumpAndSettle();
      // 칸 안에 위 안내와 같은 글을 다시 쓰지 않는다.
      expect(findText('그림의 이름을 소리 내어 말해 보세요.'), findsNothing);
      final card = tester.getRect(find.byType(Card).last);
      final image = tester.getRect(find.byType(Image));
      expect(image.height, greaterThan(card.height - 2 * AppGap.m - 4));
      await tester.tap(findText('안내 보기'));
      await tester.pump();
      expect(tester.getRect(find.byType(Card).last), card);
      expect(tester.getRect(find.byType(Image)), image);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('simple reaction: circle switches at once; speed in ms', (
    tester,
  ) async {
    final clock = ProgramClock();
    await start(tester, PreviewKind.simpleReaction, [
      const LocalProgramContentRepository().create(
        activity(PreviewKind.simpleReaction),
        0,
        0,
      ),
    ], clock: clock);
    expect(
      find.descendant(
        of: find.byType(ReactionCircle),
        matching: find.byType(AnimatedContainer),
      ),
      findsNothing,
    );
    for (
      var i = 0;
      i < 6 &&
          find
              .byKey(const ValueKey('preview_phase_response'))
              .evaluate()
              .isEmpty;
      i++
    ) {
      clock.now += 3000;
      await tester.pump(const Duration(milliseconds: 25));
    }
    // 원이 나온 바로 그 프레임에 이미 보라 원이다(중간 모양 없음).
    expect(find.byKey(const ValueKey('reaction_lit')), findsOneWidget);
    clock.now += 432;
    await tester.tap(find.byKey(const ValueKey('preview_choice_0')));
    await tester.pump();
    expect(findText('맞았어요!'), findsOneWidget);
    expect(findTextContaining(RegExp(r'^반응 속도 \d+ms$')), findsOneWidget);
    expect(findTextContaining('초'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'free recall: submit stays off until a word is typed; shows n of m',
    (tester) async {
      final words = ['바나나', '양파', '사자', '빗', '치마', '자전거'];
      await start(tester, PreviewKind.freeRecall, [
        PreviewTrial(condition: 'recall', learning: words, recallOnly: true),
      ]);
      await tester.pumpAndSettle();
      FilledButton submit() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('recall_submit')),
      );
      expect(submit().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '사자, 빗 바나나');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('recall_submit')));
      await tester.pumpAndSettle();
      expect(findText('6개 중 3개 기억했어요'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
