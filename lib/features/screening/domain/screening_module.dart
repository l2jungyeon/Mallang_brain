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

abstract class GuidelineRetryModule {
  bool get supportsGuidelineRetry;
  Future<void> retryGuideline(String analysisId);
}
