import '../domain/models.dart';
import '../domain/screening_module.dart';

/// Keeps unimplemented demo steps out of the real input upload contract.
class PlaceholderScreeningModule
    implements ScreeningModule, SessionRequestLifecycle, GuidelineRetryModule {
  PlaceholderScreeningModule(this.delegate);
  final ScreeningModule delegate;
  @override
  bool get supportsGuidelineRetry =>
      delegate is GuidelineRetryModule &&
      (delegate as GuidelineRetryModule).supportsGuidelineRetry;
  @override
  Future<void> retryGuideline(String analysisId) async {
    if (!supportsGuidelineRetry) {
      throw StateError('Guideline retry unavailable');
    }
    await (delegate as GuidelineRetryModule).retryGuideline(analysisId);
  }

  final Map<String, SessionInput> _jobs = {};
  final Set<String> _released = {};
  static const _placeholders = {
    ScreeningTaskType.trailMakingB,
    ScreeningTaskType.delayedRecall,
  };

  @override
  Future<String> submit(SessionInput input) async {
    if (_released.contains(input.sessionId)) {
      throw StateError('Session released');
    }
    final collected = input.attempts
        .where((a) => !_placeholders.contains(a.type))
        .toList();
    if (collected.isEmpty) throw StateError('No collected inputs');
    final id = await delegate.submit(
      SessionInput(input.sessionId, collected, protocolId: input.protocolId),
    );
    if (_released.contains(input.sessionId)) {
      await delegate.cancel(id);
      throw StateError('Session released');
    }
    _jobs[id] = input;
    return id;
  }

  @override
  Future<ScreeningResult> getStatus(String analysisId) async {
    final input = _jobs[analysisId];
    if (input == null) throw StateError('Unknown job');
    final result = await delegate.getStatus(analysisId);
    if (_released.contains(input.sessionId)) {
      throw StateError('Session released');
    }
    final tasks = input.attempts
        .map(
          (a) => _placeholders.contains(a.type)
              ? TaskResult(
                  a.type,
                  a.id,
                  TaskStatus.notEvaluated,
                  null,
                  null,
                  qualityFlags: const ['placeholder_input_not_collected'],
                )
              : result.tasks.firstWhere(
                  (t) => t.type == a.type,
                  orElse: () => TaskResult(
                    a.type,
                    a.id,
                    TaskStatus.notEvaluated,
                    null,
                    null,
                  ),
                ),
        )
        .toList();
    return ScreeningResult(
      analysisId: result.analysisId,
      sessionId: result.sessionId,
      protocolId: result.protocolId,
      status:
          result.status == JobStatus.succeeded &&
              tasks.any((t) => t.status == TaskStatus.notEvaluated)
          ? JobStatus.partial
          : result.status,
      tasks: tasks,
      domains: result.domains,
      guidelineStatus: result.guidelineStatus,
      guideline: result.guideline,
      recommendations: result.recommendations,
      guidelineErrorCode: result.guidelineErrorCode,
      resultRevision: result.resultRevision,
    );
  }

  @override
  Future<void> cancel(String analysisId) async {
    _jobs.remove(analysisId);
    await delegate.cancel(analysisId);
  }

  @override
  Future<void> releaseSession(String clientSessionId) async {
    _released.add(clientSessionId);
    _jobs.removeWhere((_, input) => input.sessionId == clientSessionId);
    if (delegate is SessionRequestLifecycle) {
      await (delegate as SessionRequestLifecycle).releaseSession(
        clientSessionId,
      );
    }
  }
}
