import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/data/wav_validator.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/audio_ports.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'audio_test_support.dart';
import 'screening_test.dart' show ControlledModule, flush, fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAudioClock clock;
  late FakeRecorder recorder;
  late FakeAudioFiles files;
  late FakeAudioPlayer player;
  late AudioCaptureController audio;
  setUp(() {
    clock = FakeAudioClock()..now = 5000;
    recorder = FakeRecorder();
    files = FakeAudioFiles();
    player = FakeAudioPlayer();
    audio = AudioCaptureController(
      context: AudioContext(
        sessionId: 'synthetic_session',
        attemptId: 'synthetic_attempt',
        stepId: 'picture_description',
        phase: 'single',
        protocol: pictureAudioProtocol,
        clock: clock,
      ),
      recorder: recorder,
      player: player,
      files: files,
      automaticTicks: false,
    );
  });
  tearDown(() async {
    await audio.close();
    audio.dispose();
  });

  test(
    'request denied, permanent denial, explicit settings and grant refresh',
    () async {
      recorder.permissionValue = MicrophonePermission.denied;
      await audio.start();
      expect(audio.stage, AudioStage.denied);
      expect(recorder.starts, 0);
      recorder.permissionValue = MicrophonePermission.permanentlyDenied;
      await audio.start();
      await audio.start();
      expect(audio.stage, AudioStage.permanentlyDenied);
      expect(recorder.requests, 2);
      await audio.openPermissionSettings();
      expect(recorder.settings, 1);
      recorder.permissionValue = MicrophonePermission.granted;
      await audio.refreshPermission();
      expect(audio.stage, AudioStage.ready);
      await audio.start();
      expect(audio.stage, AudioStage.recording);
    },
  );
  test(
    'unsupported permission and encoder cannot start or create valid input',
    () async {
      recorder.permissionValue = MicrophonePermission.unsupported;
      await audio.start();
      expect(audio.stage, AudioStage.unsupported);
      expect(files.files, isEmpty);
      expect(audio.capture, isNull);
    },
  );
  test('unsupported WAV encoder is reported without fallback', () async {
    recorder.encoderSupported = false;
    await audio.start();
    expect(audio.stage, AudioStage.unsupported);
    expect(recorder.starts, 0);
  });
  test(
    'successful capture, preview, submission and ownership transfer',
    () async {
      final first = audio.start();
      final duplicate = audio.start();
      await Future.wait([first, duplicate]);
      expect(recorder.starts, 1);
      expect(audio.canSubmit, isFalse);
      clock.now += 1100;
      await Future.wait([audio.stop(), audio.stop()]);
      expect(recorder.stops, 1);
      expect(audio.stage, AudioStage.captured);
      final capture = audio.capture!;
      expect(capture.startedSessionMs, 5000);
      expect(capture.stoppedSessionMs, 6100);
      expect(capture.file.facts.durationMs, 1000);
      expect(capture.recorderReported.sampleRateHz, isNull);
      await audio.togglePlayback();
      expect(audio.playing, isTrue);
      final prepared = await audio.prepareSubmission();
      expect(prepared, same(capture));
      expect(audio.playing, isFalse);
      audio.transferToSession();
      await audio.close();
      expect(files.files.containsKey(capture.path), isTrue);
      final json = jsonDecode(jsonEncode(capture.toJson()));
      expect(json.containsKey('path'), isFalse);
      expect(json['requested']['duration_ms'], isNull);
      expect(json['file_verified']['duration_ms'], 1000);
      expect(json['recorder_reported']['verification'], 'not_reported');
      expect(json['capture_elapsed_ms'], 1100);
      expect(json['demo_maximum_recording_ms'], 120000);
      await files.delete(capture.path); // session owner cleanup
    },
  );
  test(
    'preview completion/failure stay separate from capture validity',
    () async {
      await audio.start();
      clock.now += 1000;
      await audio.stop();
      await audio.togglePlayback();
      player.completionEvents.add(null);
      await flush();
      expect(audio.playing, isFalse);
      player.fail = true;
      await audio.togglePlayback();
      expect(audio.playbackFailed, isTrue);
      expect(audio.canSubmit, isTrue);
    },
  );
  test(
    'missing and zero audio cannot complete; unsubmitted files are deleted',
    () async {
      await audio.start();
      clock.now += 1000;
      files.files.clear();
      await audio.stop();
      expect(audio.stage, AudioStage.invalid);
      expect(audio.capture, isNull);
      expect(await audio.prepareSubmission(), isNull);
    },
  );
  test('header-only file is invalid', () {
    expect(
      () => inspectDemoWav(syntheticWav(durationMs: 0), pictureAudioProtocol),
      throwsFormatException,
    );
    expect(
      () => inspectDemoWav(Uint8List(0), pictureAudioProtocol),
      throwsFormatException,
    );
  });
  test('WAV parser detects truncation, corrupted block alignment and format mismatch', () {
    final good = syntheticWav();
    expect(
      inspectDemoWav(good, pictureAudioProtocol).facts.sampleRateHz,
      16000,
    );
    expect(
      () => inspectDemoWav(
        good.sublist(0, good.length - 1),
        pictureAudioProtocol,
      ),
      throwsFormatException,
    );
    final damaged = syntheticWav();
    ByteData.sublistView(damaged).setUint16(32, 4, Endian.little);
    expect(
      () => inspectDemoWav(damaged, pictureAudioProtocol),
      throwsFormatException,
    );
    expect(
      () => inspectDemoWav(syntheticWav(rate: 8000), pictureAudioProtocol),
      throwsFormatException,
    );
    expect(
      () => inspectDemoWav(syntheticWav(channels: 2), pictureAudioProtocol),
      throwsFormatException,
    );
  });
  test(
    'late start after cancel is cancelled and never becomes captured',
    () async {
      recorder.startWait = Completer<void>();
      final starting = audio.start();
      await flush();
      expect(recorder.starts, 1);
      final closing = audio.close();
      recorder.startWait!.complete();
      await starting;
      await closing;
      expect(audio.stage, AudioStage.interrupted);
      expect(recorder.cancels, 1);
      expect(files.files, isEmpty);
      expect(audio.capture, isNull);
      expect(recorder.disposals, 1);
    },
  );
  test(
    'late stop after interruption never validates and stop is issued once',
    () async {
      await audio.start();
      clock.now += 1000;
      recorder.stopWait = Completer<String?>();
      final stopping = audio.stop();
      await flush();
      final closing = audio.close();
      recorder.stopWait!.complete(recorder.path);
      await stopping;
      await closing;
      expect(recorder.stops, 1);
      expect(recorder.cancels, 0);
      expect(audio.capture, isNull);
      expect(files.files, isEmpty);
    },
  );
  test(
    'recorder start and stop failure clean up without successful capture',
    () async {
      recorder.startError = true;
      await audio.start();
      expect(audio.stage, AudioStage.error);
      expect(files.files, isEmpty);
      expect(recorder.cancels, 1);
    },
  );
  test(
    'stop failure cancels native recording and rejects submission',
    () async {
      await audio.start();
      clock.now += 1000;
      recorder.stopError = true;
      await audio.stop();
      expect(audio.stage, AudioStage.error);
      expect(recorder.cancels, 1);
      expect(files.files, isEmpty);
      expect(audio.canSubmit, isFalse);
    },
  );
  test(
    'OS recorder interruption and dispose cannot create completed input',
    () async {
      await audio.start();
      recorder.interruptionEvents.add(null);
      await flush();
      await audio.close();
      expect(audio.stage, AudioStage.interrupted);
      expect(audio.capture, isNull);
      expect(files.files, isEmpty);
    },
  );
  test(
    'cleanup failure is observable without losing ownership of pending file',
    () async {
      await audio.start();
      files.deletionError = true;
      await audio.close();
      expect(audio.cleanupFailed, isTrue);
      expect(files.files.length, 1);
    },
  );

  for (final task in ['semantic_fluency', 'picture_description']) {
    test(
      '$task monotonic expiry, delayed tick and manual stop race stop once',
      () async {
        final protocol = AudioProtocol(
          id: 'synthetic_time_demo',
          taskType: task,
          maximumMs: 1000,
        );
        final timed = AudioCaptureController(
          context: AudioContext(
            sessionId: 's',
            attemptId: 'time',
            stepId: 'time',
            phase: 'single',
            protocol: protocol,
            clock: clock,
          ),
          recorder: FakeRecorder(),
          player: FakeAudioPlayer(),
          files: FakeAudioFiles(),
          automaticTicks: false,
        );
        await timed.start();
        clock.now += 700;
        timed.tick();
        expect(timed.remainingMs, 300);
        clock.now += 900;
        timed.tick();
        timed.tick();
        await timed.stop();
        await flush();
        expect((timed.recorder as FakeRecorder).stops, 1);
        expect(timed.stage, AudioStage.captured);
        expect(
          timed.capture!.stopReason,
          task == 'semantic_fluency' ? 'time_limit' : 'maximum',
        );
        expect(
          timed.capture!.stoppedSessionMs - timed.capture!.startedSessionMs,
          1600,
        );
        await timed.close();
        timed.dispose();
      },
    );
  }

  test('session lifecycle ignores permission dialog inactive but cancels recording inactive', () async {
    final module = ControlledModule();
    final c = ScreeningController(
      module,
      plan: ScreeningPlan(
        id: 'demo_audio',
        steps: [defaultScreeningPlan.steps[1]],
      ),
      audioFactory: (_) => audio,
    );
    c.start();
    recorder.permissionWait = Completer<MicrophonePermission>();
    final pending = audio.start();
    c.handleLifecycle(AppLifecycleState.inactive);
    expect(c.stage, SessionStage.collecting);
    recorder.permissionWait!.complete(MicrophonePermission.granted);
    await pending;
    c.handleLifecycle(AppLifecycleState.inactive);
    await c.cleanup;
    expect(c.stage, SessionStage.cancelled);
    expect(c.attempts.single.status, InputStatus.interrupted);
    expect(module.submits, 0);
    c.dispose();
  });
  test(
    'actual background during permission request invalidates a late grant',
    () async {
      final c = ScreeningController(
        ControlledModule(),
        plan: ScreeningPlan(
          id: 'demo_audio',
          steps: [defaultScreeningPlan.steps[1]],
        ),
        audioFactory: (_) => audio,
      )..start();
      recorder.permissionWait = Completer<MicrophonePermission>();
      final pending = audio.start();
      c.handleLifecycle(AppLifecycleState.paused);
      recorder.permissionWait!.complete(MicrophonePermission.granted);
      await pending;
      await c.cleanup;
      expect(c.stage, SessionStage.cancelled);
      expect(recorder.starts, 0);
      c.dispose();
    },
  );
  test('session submission preserves file through next state then cleans at new session', () async {
    final module = ControlledModule();
    final environments = <AudioCaptureController>[];
    final c = ScreeningController(
      module,
      plan: ScreeningPlan(
        id: 'demo_audio',
        steps: [defaultScreeningPlan.steps[1]],
      ),
      audioFactory: (context) {
        final created = fakeAudioController(context);
        environments.add(created);
        return created;
      },
    )..start();
    final oldId = c.currentAttempt!.id;
    c.completeDemo(ScreeningTaskType.pictureDescription);
    expect(module.submits, 0);
    await completeAudio(c);
    await flush();
    final submitted = environments.first;
    await submitted.close();
    final owned = submitted.files as FakeAudioFiles;
    expect(owned.files.length, 1);
    expect(c.attempts.single.audioInput!.attemptId, oldId);
    expect(c.attempts.single.toMetadataJson()['audio_metadata'], isNotNull);
    final lateResult = module.responses.single;
    c.start();
    await c.cleanup;
    expect(owned.files, isEmpty);
    expect(c.currentAttempt!.id, isNot(oldId));
    lateResult.complete(ScreeningResult.fromJson(fixture()));
    await flush();
    expect(c.stage, SessionStage.collecting);
    expect(c.result, isNull);
    c.dispose();
    await c.cleanup;
  });
  test('late file validation after close cannot make capture ready', () async {
    await audio.start();
    clock.now += 1000;
    files.validationWait = Completer<VerifiedAudioFile>();
    final stopping = audio.stop();
    await flush();
    expect(audio.stage, AudioStage.validating);
    final closing = audio.close();
    files.validationWait!.complete(
      inspectDemoWav(syntheticWav(), pictureAudioProtocol),
    );
    await stopping;
    await closing;
    expect(audio.stage, AudioStage.interrupted);
    expect(audio.capture, isNull);
    expect(files.files, isEmpty);
  });
  test(
    'late submission validation after new session cannot advance or submit',
    () async {
      final module = ControlledModule();
      final c = ScreeningController(
        module,
        plan: ScreeningPlan(
          id: 'demo_audio',
          steps: [defaultScreeningPlan.steps[1]],
        ),
        audioFactory: fakeAudioController,
      )..start();
      final old = c.audio!;
      await old.start();
      await old.stop();
      final fileStore = old.files as FakeAudioFiles;
      fileStore.validationWait = Completer<VerifiedAudioFile>();
      final submission = c.submitAudio(c.currentAttempt!.id);
      await flush();
      c.start();
      await c.cleanup;
      fileStore.validationWait!.complete(
        inspectDemoWav(syntheticWav(), pictureAudioProtocol),
      );
      await submission;
      expect(module.submits, 0);
      expect(c.stage, SessionStage.collecting);
      expect(c.progress, 0);
      expect(fileStore.files, isEmpty);
      c.dispose();
      await c.cleanup;
    },
  );
  test(
    'invalid audio keeps task visible and rerecord archives invalid attempt',
    () async {
      final c = ScreeningController(
        ControlledModule(),
        plan: ScreeningPlan(
          id: 'demo_audio',
          steps: [defaultScreeningPlan.steps[1]],
        ),
        audioFactory: fakeAudioController,
      )..start();
      final old = c.audio!;
      await old.start();
      (old.files as FakeAudioFiles).files.clear();
      await old.stop();
      expect(c.currentTask, ScreeningTaskType.pictureDescription);
      expect(c.currentAttempt!.status, InputStatus.invalid);
      c.restartAudio(c.currentAttempt!.id);
      await c.cleanup;
      expect(c.attempts.first.status, InputStatus.invalid);
      expect(c.currentAttempt!.status, InputStatus.collecting);
      c.dispose();
      await c.cleanup;
    },
  );
  test('rerecord replaces attempt, discards preview/file and cannot reuse stale submit', () async {
    final module = ControlledModule();
    final c = ScreeningController(
      module,
      plan: ScreeningPlan(
        id: 'demo_audio',
        steps: [defaultScreeningPlan.steps[1]],
      ),
      audioFactory: fakeAudioController,
    )..start();
    final old = c.audio!;
    await old.start();
    await old.stop();
    await old.togglePlayback();
    final oldId = c.currentAttempt!.id;
    c.restartAudio(oldId);
    await c.cleanup;
    expect(c.attempts.first.status, InputStatus.interrupted);
    expect(c.currentAttempt!.id, isNot(oldId));
    expect((old.files as FakeAudioFiles).files, isEmpty);
    expect((old.player as FakeAudioPlayer).disposals, 1);
    await c.submitAudio(oldId);
    expect(module.submits, 0);
    c.dispose();
    await c.cleanup;
  });
}
