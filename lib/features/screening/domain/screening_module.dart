import 'audio_input.dart';
import 'models.dart';

abstract class ScreeningModule {
  Future<String> submit(SessionInput input);
  Future<ScreeningResult> getStatus(String analysisId);
  Future<void> cancel(String analysisId);
}

/// Optional lifecycle: settle/cancel pending upload before session file deletion.
abstract class SessionRequestLifecycle {
  Future<void> releaseSession(String clientSessionId);
}

/// Optional: a server-provided picture for the picture-description task.
/// Returns null when unavailable; the app then uses its own scene.
abstract class PictureStimulusSource {
  Future<PictureStimulus?> loadPictureStimulus();
}

abstract class GuidelineRetryModule {
  bool get supportsGuidelineRetry;
  Future<void> retryGuideline(String analysisId);
}
