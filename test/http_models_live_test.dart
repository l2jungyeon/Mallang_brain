// Joint live check: CDT + speech + Q5 real analyzers on one server.
//
// Run against a server started with
//   CDT_PRELOAD=1 REAL_ANALYZERS=cdt,speech,tmt_recall GUIDELINE_MODE=mock
// flutter test test/http_models_live_test.dart \
//   --dart-define=TEST_API_BASE_URL=http://127.0.0.1:<port> \
//   --dart-define=TEST_REAL_MODELS=true
//
// Inputs are synthetic (a drawn line, a test tone), so the models may score
// them low or mark them insufficient. The test checks the wiring: every row
// comes from a real model, nothing silently falls back to Mock, and Q5 runs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/screening/data/api_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/q5_input.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'cdt_test_support.dart';
import 'http_live_test.dart' show SyntheticDiskFiles, SyntheticWritingRecorder;

const baseUrl = String.fromEnvironment('TEST_API_BASE_URL');
const realModels = bool.fromEnvironment('TEST_REAL_MODELS');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  test(
    'five tasks reach CDT, speech and Q5 real analyzers together',
    () async {
      final png = await samplePng();
      final directory = await Directory.systemTemp.createTemp(
        'mallang_models_live_',
      );
      final client = ApiClient(baseUrl);
      final controller = ScreeningController(
        ApiScreeningModule(client, uploadAllowed: true),
        plan: fiveTaskQ5DemoPlan,
        collectRecallDetail: true,
        cdtExporter: FakeCdtExporter(png),
        audioFactory: (context) => AudioCaptureController(
          context: context,
          recorder: SyntheticWritingRecorder(),
          player: FakeAudioPlayer(),
          files: SyntheticDiskFiles(directory),
          automaticTicks: false,
        ),
      );
      try {
        controller.start();
        final recallId = controller.currentAttempt!.id;
        controller.submitRecall(
          recallId,
          'delayed_recall_learning',
          '우산 사과 우산 포도',
        );
        await completeClock(controller);
        for (var i = 0; i < 2; i++) {
          final audio = controller.audio!;
          await audio.start();
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await audio.stop();
          await controller.submitAudio(controller.currentAttempt!.id);
        }
        controller.submitTmtB(
          controller.currentAttempt!.id,
          const TmtBInput(
            elapsedMs: 83422,
            commissionErrors: 1,
            omissionErrors: 0,
            timedOut: false,
          ),
        );
        controller.submitRecall(recallId, 'delayed_recall_recall', '사과 기차');
        // CDT inference on CPU and the Q5 subprocess can take a while.
        final deadline = DateTime.now().add(const Duration(minutes: 3));
        while (controller.stage == SessionStage.processing &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(
          controller.stage,
          SessionStage.result,
          reason: 'failure: ${controller.analysisFailure}',
        );
        final result = controller.result!;
        expect(result.analysisMode, 'mixed');
        final byType = {for (final t in result.tasks) t.type: t};
        for (final type in [
          ScreeningTaskType.clockDrawing,
          ScreeningTaskType.pictureDescription,
          ScreeningTaskType.semanticFluency,
        ]) {
          final row = byType[type]!;
          expect(row.isModelResult, isTrue, reason: '${type.id} fell back');
          expect(row.status, isNot(TaskStatus.notEvaluated));
          expect(row.qualityFlags, isNotEmpty, reason: '${type.id} limits');
        }
        final cdt = byType[ScreeningTaskType.clockDrawing]!;
        if (cdt.status == TaskStatus.succeeded) {
          expect(cdt.maxScore, 5);
          expect(cdt.rawScore, inInclusiveRange(0, 5));
        }
        expect(result.q5Result?.failed, isFalse);
        expect(result.q5Result?.followUpSuggested, isA<bool>());
        expect(result.hasModelResults, isTrue);
        expect(result.guidelineStatus, 'succeeded');
        final guide = result.guideline!;
        expect(guide['provenance'], 'mock');
        expect(guide['input_analysis_mode'], 'mixed');
        final notes = {
          for (final note in guide['task_notes'] as List)
            note['task_type']: note['text'],
        };
        expect(
          notes['trail_making_b'],
          '선을 잇는 데 1분 23초가 걸렸어요. 순서 실수는 1번, 잇지 못한 동그라미는 0개예요.',
        );
        expect(
          notes['delayed_recall'],
          '사과는 즉시 회상과 지연 회상에서 모두 기억했어요. 우산은 즉시 회상에서만, 기차는 지연 회상에서만 떠올렸어요.',
        );
        expect(
          notes.keys,
          containsAll([
            'clock_drawing',
            'picture_description',
            'semantic_fluency',
          ]),
        );
        // Domains backed by a model row must not carry Mock demo levels.
        for (final domain in result.domains) {
          expect(domain.level, isNot(startsWith('demo_')), reason: domain.id);
        }
      } finally {
        controller.dispose();
        await controller.cleanup;
        await directory.delete(recursive: true);
        client.dio.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
    skip: baseUrl.isEmpty || !realModels
        ? 'requires a server with REAL_ANALYZERS=cdt,speech,tmt_recall, '
              'TEST_API_BASE_URL and TEST_REAL_MODELS=true'
        : false,
  );
}
