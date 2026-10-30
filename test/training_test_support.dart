import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_controller.dart';
import 'package:mallang_brain/features/programs/training_catalog.dart';

/// Exercise the real interactive contracts, not a synthetic choose(0) bypass.
bool completeAddedTraining(QuizPreviewController c) {
  if (c.trial.selfCheck) {
    c.revealName();
    return true;
  }
  if (c.spec.kind == PreviewKind.gridCopy) {
    for (final cell in c.trial.referenceCells) {
      c.tapGrid(cell);
    }
    c.submitGrid();
    return true;
  }
  if (c.spec.kind == PreviewKind.netPuzzle) {
    final source = TrainingCatalog.entries.singleWhere(
      (e) => e['id'] == c.trial.id.split(':').first,
    );
    final goal = List<int>.from(source['stimulus']['solution'] as List);
    for (var i = 0; i < goal.length && c.stage == PreviewStage.response; i++) {
      for (var turn = 0; c.netTiles[i] != goal[i] && turn < 4; turn++) {
        expect(c.trial.fixedTiles.contains(i), false);
        c.turnTile(i);
      }
    }
    expect(c.stage, PreviewStage.feedback);
    return true;
  }
  return false;
}
