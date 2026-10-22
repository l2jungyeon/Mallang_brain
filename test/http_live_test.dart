import 'dart:io';
import 'dart:typed_data';

import 'package:mallang_brain/features/screening/data/placeholder_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/programs/program_repository.dart';
import 'package:mallang_brain/features/screening/data/api_screening_module.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/audio_ports.dart';
import 'package:mallang_brain/features/screening/data/wav_validator.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'cdt_test_support.dart';
import 'http_test_support.dart';
import 'audio_test_support.dart';

const baseUrl = String.fromEnvironment('TEST_API_BASE_URL');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async {
    png = await samplePng();
    HttpOverrides.global = null;
  });
  test(
    'five-task controller reaches HTTP result without uploading placeholders',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'mallang_controller_synthetic_',
      );
      final client = ApiClient(baseUrl);
      final controller = ScreeningController(
        PlaceholderScreeningModule(
          ApiScreeningModule(client, uploadAllowed: true),
        ),
        plan: fiveTaskRuntimePlan,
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
        controller.completeDemo(
          ScreeningTaskType.delayedRecall,
          expectedStepId: 'delayed_recall_learning',
        );
        await completeClock(controller);
        for (var i = 0; i < 2; i++) {
          final audio = controller.audio!;
          await audio.start();
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await audio.stop();
          expect(audio.stage, AudioStage.captured);
          await controller.submitAudio(controller.currentAttempt!.id);
        }
        controller.completeDemo(
          ScreeningTaskType.trailMakingB,
          expectedStepId: 'trail_making_b',
        );
        controller.completeDemo(
          ScreeningTaskType.delayedRecall,
          expectedStepId: 'delayed_recall_recall',
        );
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while (controller.stage == SessionStage.processing &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(controller.stage, SessionStage.result);
        expect(controller.result!.status, JobStatus.partial);
        expect(controller.result!.tasks.length, 5);
        expect(
          controller.result!.tasks
              .where((t) => t.status == TaskStatus.notEvaluated)
              .length,
          2,
        );
        expect(
          controller.attempts.where((a) => a.audioInput != null).length,
          2,
        );
      } finally {
        controller.dispose();
        await controller.cleanup;
        expect(await directory.list().isEmpty, isTrue);
        await directory.delete();
        client.dio.close();
      }
    },
    skip: baseUrl.isEmpty
        ? 'requires local synthetic fixture server and TEST_API_BASE_URL'
        : false,
  );
  for (final scenario in [
    'completed',
    'partial',
    'error',
    'failed',
    'guideline_error',
  ]) {
    test(
      'real HTTP synthetic input contract: $scenario',
      () async {
        final fixture = await SyntheticHttpInput.create(png);
        final client = ApiClient(baseUrl);
        final module = ApiScreeningModule(
          client,
          uploadAllowed: true,
          scenario: scenario,
        );
        try {
          final id = await module.submit(fixture.input);
          ScreeningResult? result;
          for (var i = 0; i < 3; i++) {
            try {
              result = await module.getStatus(id);
            } on ApiFailure {
              if (scenario != 'error' || i != 0) rethrow;
              continue;
            }
            if (result.status != JobStatus.processing &&
                result.status != JobStatus.queued) {
              break;
            }
          }
          expect(result, isNotNull);
          expect(
            result!.status,
            scenario == 'partial'
                ? JobStatus.partial
                : scenario == 'failed'
                ? JobStatus.failed
                : JobStatus.succeeded,
          );
          expect(
            result.domains
                .where((d) => d.status == DomainStatus.notEvaluated)
                .length,
            greaterThanOrEqualTo(3),
          );
          if (scenario == 'completed') {
            expect(result.tasks.length, 3);
            expect(result.tasks.every((t) => t.rawScore == null), isTrue);
            expect(
              result.tasks.first.clientAttemptId,
              fixture.input.attempts.first.id,
            );
            expect(result.tasks.first.modelVersion, 'mock_v1');
            final programs = ApiProgramRepository(client);
            final catalogue = await programs.load();
            expect(
              catalogue.map((p) => p.id),
              contains(result.recommendations.first.programId),
            );
            expect(catalogue.map((p) => p.id).toSet().length, catalogue.length);
            expect(
              (await programs.getById(result.recommendations.first.programId))
                  .id,
              result.recommendations.first.programId,
            );
          }
          if (['partial', 'failed', 'guideline_error'].contains(scenario)) {
            expect(result.guidelineStatus, 'failed');
            expect(result.guideline, isNull);
          }
          await module.cancel(id);
          expect((await module.getStatus(id)).status, JobStatus.cancelled);
        } finally {
          await module.releaseSession(fixture.input.sessionId);
          await fixture.dispose();
          client.dio.close();
        }
      },
      skip: baseUrl.isEmpty
          ? 'requires local synthetic fixture server and TEST_API_BASE_URL'
          : false,
    );
  }
}

class SyntheticWritingRecorder extends FakeRecorder {
  @override
  Future<void> start(String path, AudioProtocol protocol) async {
    await super.start(path, protocol);
    await File(path).writeAsBytes(syntheticWav());
  }
}

class SyntheticDiskFiles implements AudioFileStore {
  SyntheticDiskFiles(this.directory);
  final Directory directory;
  final Set<String> owned = {};
  static int serial = 0;
  @override
  Future<String> createPath(String attemptId) async {
    final path =
        '${directory.path}${Platform.pathSeparator}synthetic_${serial++}.wav';
    owned.add(path);
    return path;
  }

  @override
  Future<VerifiedAudioFile> validate(
    String path,
    AudioProtocol protocol,
  ) async {
    if (!owned.contains(path)) {
      throw const FormatException('Unknown synthetic file');
    }
    return inspectDemoWav(await File(path).readAsBytes(), protocol);
  }

  @override
  Future<bool> delete(String path) async {
    if (!owned.remove(path)) return false;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    return true;
  }
}
