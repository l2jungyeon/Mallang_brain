import 'audio_input.dart';

enum MicrophonePermission { granted, denied, permanentlyDenied, unsupported }

abstract interface class RecorderPort {
  Future<MicrophonePermission> permission({required bool request});
  Future<bool> openSettings();
  Future<bool> supportsWav();
  Future<void> start(String path, AudioProtocol protocol);
  Future<String?> stop();
  Future<void> cancel();
  Future<void> dispose();
  AudioFacts get reported;
  Stream<void> get interruptions;
}

abstract interface class AudioPlayerPort {
  Future<void> play(String path);
  Future<void> stop();
  Future<void> dispose();
  Stream<void> get completed;
}

abstract interface class AudioFileStore {
  Future<String> createPath(String attemptId);
  Future<VerifiedAudioFile> validate(String path, AudioProtocol protocol);

  /// False means cleanup failed; never log paths or raw recordings.
  Future<bool> delete(String path);
}
