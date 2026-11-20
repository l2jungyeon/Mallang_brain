import '../domain/audio_input.dart';
import '../domain/models.dart';
import '../domain/screening_module.dart';

/// Keeps unimplemented demo steps out of the real input upload contract.
class PlaceholderScreeningModule
    implements
        ScreeningModule,
        SessionRequestLifecycle,
        GuidelineRetryModule,
        PictureStimulusSource {
  PlaceholderScreeningModule(this.delegate);
  final ScreeningModule delegate;
  @override
  Future<PictureStimulus?> loadPictureStimulus() async {
    final source = delegate;
    return source is PictureStimulusSource
        ? (source as PictureStimulusSource).loadPictureStimulus()
        : null;
  }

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
  final Set<String> _local = {};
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
    if (collected.isEmpty) {
      // 준비 중 단계만 남았으면(실제 입력 검사는 모두 건너뜀) 서버에 보내지 않는다.
      final id = 'local_${input.sessionId}';
      _jobs[id] = input;
      _local.add(id);
      return id;
    }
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
    if (_local.contains(analysisId)) {
      return localNotEvaluatedResult(
        analysisId: analysisId,
        sessionId: input.sessionId,
        protocolId: input.protocolId,
        tasks: [
          for (final a in input.attempts)
            TaskResult(
              a.type,
              a.id,
              TaskStatus.notEvaluated,
              null,
              null,
              qualityFlags: const ['placeholder_input_not_collected'],
            ),
        ],
      );
    }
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
    if (_local.remove(analysisId)) return;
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
