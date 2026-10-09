import 'dart:async';
import 'dart:typed_data';

import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/audio_ports.dart';
import 'package:mallang_brain/features/screening/domain/screening_plan.dart';
import 'package:mallang_brain/features/screening/data/wav_validator.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

Uint8List syntheticWav({
  int rate = 16000,
  int channels = 1,
  int durationMs = 1000,
}) {
  final length = rate * channels * 2 * durationMs ~/ 1000;
  final bytes = Uint8List(44 + length);
  final data = ByteData.sublistView(bytes);
  void tag(int offset, String text) {
    bytes.setRange(offset, offset + text.length, text.codeUnits);
  }

  tag(0, 'RIFF');
  data.setUint32(4, bytes.length - 8, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, channels, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * channels * 2, Endian.little);
  data.setUint16(32, channels * 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, length, Endian.little);
  return bytes;
}

class FakeAudioClock implements MonotonicClock {
  int now = 0;
  final bool advanceOnRead;
  FakeAudioClock({this.advanceOnRead = false});
  @override
  int get elapsedMs {
    if (advanceOnRead) now += 100;
    return now;
  }
}

class FakeAudioFiles implements AudioFileStore {
  final Map<String, Uint8List> files = {};
  final List<String> deleted = [];
  bool validationError = false, deletionError = false;
  Completer<VerifiedAudioFile>? validationWait;
  @override
  Future<String> createPath(String attemptId) async {
    final path = 'synthetic_$attemptId.wav';
    files[path] = syntheticWav();
    return path;
  }

  @override
  Future<VerifiedAudioFile> validate(
    String path,
    AudioProtocol protocol,
  ) async {
    if (validationWait != null) return validationWait!.future;
    if (validationError || !files.containsKey(path)) {
      throw const FormatException('Synthetic invalid file');
    }
    return inspectDemoWav(files[path]!, protocol);
  }

  @override
  Future<bool> delete(String path) async {
    if (deletionError) return false;
    deleted.add(path);
    files.remove(path);
    return true;
  }
}

class FakeRecorder implements RecorderPort {
  MicrophonePermission permissionValue = MicrophonePermission.granted;
  Completer<MicrophonePermission>? permissionWait;
  Completer<void>? startWait;
  Completer<String?>? stopWait;
  String? path;
  int starts = 0,
      stops = 0,
      cancels = 0,
      disposals = 0,
      requests = 0,
      settings = 0;
  bool encoderSupported = true, startError = false, stopError = false;
  final interruptionEvents = StreamController<void>.broadcast();
  @override
  AudioFacts get reported => const AudioFacts(verification: 'not_reported');
  @override
  Stream<void> get interruptions => interruptionEvents.stream;
  @override
  Future<MicrophonePermission> permission({required bool request}) async {
    if (request) requests++;
    return permissionWait?.future ?? permissionValue;
  }

  @override
  Future<bool> openSettings() async {
    settings++;
    return true;
  }

  @override
  Future<bool> supportsWav() async => encoderSupported;
  @override
  Future<void> start(String path, AudioProtocol protocol) async {
    starts++;
    this.path = path;
    if (startError) throw StateError('Synthetic start failure');
    await startWait?.future;
  }

  @override
  Future<String?> stop() async {
    stops++;
    if (stopError) throw StateError('Synthetic stop failure');
    return stopWait?.future ?? path;
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await interruptionEvents.close();
  }
}

class FakeAudioPlayer implements AudioPlayerPort {
  int plays = 0, stops = 0, disposals = 0;
  bool fail = false;
  final completionEvents = StreamController<void>.broadcast();
  @override
  Stream<void> get completed => completionEvents.stream;
  @override
  Future<void> play(String path) async {
    plays++;
    if (fail) throw StateError('Synthetic playback failure');
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await completionEvents.close();
  }
}

AudioCaptureController fakeAudioController(AudioContext context) =>
    AudioCaptureController(
      context: AudioContext(
        sessionId: context.sessionId,
        attemptId: context.attemptId,
        stepId: context.stepId,
        phase: context.phase,
        protocol: context.protocol,
        clock: FakeAudioClock(advanceOnRead: true),
      ),
      recorder: FakeRecorder(),
      player: FakeAudioPlayer(),
      files: FakeAudioFiles(),
      automaticTicks: false,
    );
Future<void> completeAudio(ScreeningController controller) async {
  final audio = controller.audio!;
  await audio.start();
  await audio.stop();
  await controller.submitAudio(audio.context.attemptId);
}
