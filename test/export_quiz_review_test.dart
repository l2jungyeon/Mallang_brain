import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/programs/adaptive_content.dart';
import 'package:mallang_brain/features/programs/adaptive_program.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_content.dart';
import 'package:mallang_brain/features/programs/preview/quiz_preview_trials.dart';
import 'package:mallang_brain/features/programs/training_catalog.dart';

Map<String, Object?> serializeTrial(PreviewTrial t) => {
  'id': t.id,
  'level': t.level,
  'condition': t.condition,
  'text': t.text,
  'choices': t.choices,
  'answer': t.answer,
  'answer_text': t.answerText,
  'image_asset': t.imageAsset,
  'learning': t.learning,
  'learning_only': t.learningOnly,
  'recall_only': t.recallOnly,
  'manual_learning': t.manualLearning,
  'self_check': t.selfCheck,
  'go': t.go,
  'side': t.side,
  'cue_side': t.cueSide,
  'sequence': t.sequence,
  'reverse': t.reverse,
  'cells': t.cells,
  'reference_cells': t.referenceCells,
  'matrix_size': t.matrixSize,
  'tiles': t.tiles,
  'fixed_tiles': t.fixedTiles,
  'initial_pegs': t.initialPegs,
  'goal': t.goal,
  'angle': t.angle,
  'mirror': t.mirror,
  'color': t.color,
  'variant': t.variant,
  'foreperiod_ms': t.foreperiodMs,
  'critical_lure': t.criticalLure,
  'study_concept_ids': t.studyConceptIds,
  'probe_concept_id': t.probeConceptId,
};

void main() {
  test(
    'export actual app content for the standalone developer review',
    () {
      const repository = LocalProgramContentRepository();
      final catalog = TrainingCatalog.entries;
      final manifest = jsonDecode(
        File('cognitive_health_data/bundled/manifest.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final rows = <Map<String, Object?>>[];
      final catalogKinds = catalog.map((e) => e['activity_type']).toSet();
      Map<String, Object?> variant(
        ProgramActivity activity,
        int level,
        int seed,
      ) => {
        'seed': seed,
        'trial': serializeTrial(repository.create(activity, level, seed)),
      };
      for (final entry in catalog) {
        final kind = PreviewKind.values.byName(
          entry['activity_type'] as String,
        );
        final activity = programActivities.firstWhere((a) => a.kind == kind);
        final generated = entry['unit_type'] == 'generator_qa_case';
        final fallback =
            generated &&
            !{
              PreviewKind.gridCopy,
              PreviewKind.netPuzzle,
              PreviewKind.ruleSwitch,
              PreviewKind.visualSearch,
            }.contains(kind);
        final variants = <Map<String, Object?>>[];
        final requestedLevel = generated
            ? entry['stimulus']['level'] as int
            : null;
        final levels = generated
            ? [requestedLevel!.clamp(0, activity.maxLevel)]
            : List.generate(activity.maxLevel + 1, (i) => i);
        for (final level in levels) {
          if (kind == PreviewKind.sentenceRoles) {
            final index = TrainingCatalog.of(kind)
                .indexWhere((e) => e['id'] == entry['id']);
            if ((index < 12) != (level == 0)) continue;
          }
          if (fallback) {
            // These four QA rows contain a seed/configuration, not a fixed
            // stimulus. Export the same supported app generator at that seed.
            variants.add(
              variant(activity, level, entry['stimulus']['seed'] as int),
            );
          } else {
            var found = 0;
            for (var seed = 0; seed < 720; seed++) {
              final trial = repository.create(activity, level, seed);
              if (!trial.id.startsWith('${entry['id']}:')) continue;
              variants.add({'seed': seed, 'trial': serializeTrial(trial)});
              if (++found == 2) break;
            }
            expect(
              found,
              2,
              reason: '${entry['id']} level $level is unreachable',
            );
          }
        }
        expect(
          variants,
          isNotEmpty,
          reason: '${entry['id']} has no app preview',
        );
        rows.add({
          'id': entry['id'],
          'origin': 'catalog',
          'kind': kind.name,
          'title': activity.spec.title,
          'instruction': activity.spec.instruction,
          'domain': activity.domain,
          'catalog_domain': entry['domains']['primary'],
          'max_level': activity.maxLevel,
          'unit_type': entry['unit_type'],
          'source': entry,
          'requested_level': requestedLevel,
          'preview_basis': fallback
              ? 'qa_seed_app_generator'
              : 'matching_catalog_item',
          'variants': variants,
        });
      }
      for (final activity in programActivities) {
        if (catalogKinds.contains(activity.kind.name)) continue;
        rows.add({
          'id': 'generator_${activity.kind.name}',
          'origin': 'existing_generator',
          'kind': activity.kind.name,
          'title': activity.spec.title,
          'instruction': activity.spec.instruction,
          'domain': activity.domain,
          'catalog_domain': null,
          'max_level': activity.maxLevel,
          'unit_type': 'existing_generator',
          'source': {
            'source_paths': activity.sourcePaths,
            'license': activity.license,
            'provenance': activity.provenance,
          },
          'requested_level': null,
          'preview_basis': 'app_generator_samples_not_exhaustive',
          'variants': [
            for (var level = 0; level <= activity.maxLevel; level++)
              for (var seed = 100; seed < 112; seed++)
                variant(activity, level, seed),
          ],
        });
      }
      expect(rows.where((r) => r['origin'] == 'catalog').length, 300);
      expect(rows.map((r) => r['kind']).toSet().length, 29);
      for (final row in rows) {
        for (final v in row['variants']! as List<Map<String, Object?>>) {
          final t = v['trial']! as Map<String, Object?>;
          if ((t['choices']! as List).isNotEmpty) {
            expect(
              t['answer'],
              inInclusiveRange(0, (t['choices']! as List).length - 1),
            );
          }
          if (t['image_asset'] != null) {
            expect(File(t['image_asset']! as String).existsSync(), true);
          }
        }
      }
      final out = File('build/quiz_review/app_trials.json');
      out.parent.createSync(recursive: true);
      out.writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'catalog_sha256': manifest['catalog_sha256'],
          'catalog_count': 300,
          'activity_count': 29,
          'existing_generator_count': rows.length - 300,
          'unit_counts': manifest['unit_counts'],
          'corsi_positions': [
            for (final p in corsiPositions) [p.$1, p.$2],
          ],
          'tower_capacities': towerCapacities,
          'entries': rows,
        }),
      );
    },
    skip: Platform.environment['EXPORT_QUIZ_REVIEW'] != '1'
        ? 'Developer export only: run cognitive_health_data/tools/export_quiz_review.py'
        : false,
  );
}
