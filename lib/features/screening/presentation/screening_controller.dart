import 'dart:async';

import '../domain/models.dart';
import '../domain/q5_input.dart';
import '../domain/analysis_failure.dart';
import '../data/analysis_failure_mapper.dart';
import '../domain/screening_module.dart';
import '../domain/cdt_input.dart';
import '../data/cdt_png_exporter.dart';
import 'cdt_drawing_controller.dart';
import '../domain/motor_check.dart';
import '../domain/screening_plan.dart';
import '../domain/audio_input.dart';
import '../data/platform_audio.dart';
import 'audio_capture_controller.dart';

import 'package:flutter/widgets.dart';

enum SessionStage { idle, collecting, processing, result, error, cancelled }

class ScreeningController extends ChangeNotifier {
  ScreeningController(
    this.module, {
    this.cdtExporter = const PngCdtExporter(),
    this.cdtClockFactory,
    this.plan = defaultScreeningPlan,
    MonotonicClock? sessionClock,
    this.audioFactory = createPlatformAudioController,
    this.pictureProtocol = pictureAudioProtocol,
    this.fluencyProtocol = fluencyAudioProtocol,
    this.collectRecallDetail = false,
  }) : _sessionClock = sessionClock ?? StopwatchMonotonicClock();
  final ScreeningModule module;
  final CdtExporter cdtExporter;
  final CdtClock Function()? cdtClockFactory;
  final ScreeningPlan plan;
  final MonotonicClock _sessionClock;
  final AudioControllerFactory audioFactory;
  final AudioProtocol pictureProtocol, fluencyProtocol;
  final bool collectRecallDetail;
  PictureStimulus? _pictureStimulus;
  Future<void>? _stimulusLoad;
  AudioCaptureController? audio;
  final List<AudioCaptureController> _sessionAudio = [];
  Future<void> cleanup = Future.value();
  bool audioCleanupFailed = false;
  ScreeningExecution? _execution;
  DelayedRecallTiming? get delayedRecallTiming => _execution?.timing;
  ScreeningPlanValidation get planValidation => validateScreeningPlan(plan);
  bool get canStartPlan => planValidation.canStart;
  List<ScreeningStep> get steps => plan.steps;
  CdtDrawingController? cdt;
  MotorOutcome? _motorOutcome;
  bool isExportingCdt = false;
  bool cdtExportFailed = false;
  SessionStage stage = SessionStage.idle;
  String? sessionId;
  String? analysisId;
  ScreeningResult? result;
  AnalysisFailure? analysisFailure;
  bool get canRetryAnalysis =>
      stage == SessionStage.error &&
      analysisFailure?.canRetry == true &&
      canStartPlan &&
      _execution?.isComplete == true &&
      !guidelineLoading;
  bool guidelineLoading = false;
  bool guidelineRefreshFailed = false;
  bool get canRetryGuideline =>
      module is GuidelineRetryModule &&
      (module as GuidelineRetryModule).supportsGuidelineRetry &&
      stage == SessionStage.result &&
      result != null &&
      (result!.guidelineStatus != 'succeeded' || guidelineRefreshFailed);
  final List<TaskAttempt> _attempts = [];
  List<TaskAttempt> get attempts => List.unmodifiable(_attempts);
  TaskAttempt? get currentAttempt =>
      stage == SessionStage.collecting && currentStep != null
      ? _attempts
            .where(
              (a) =>
                  a.type == currentStep!.taskType &&
                  (a.status == InputStatus.collecting ||
                      (a.status == InputStatus.invalid && a.endedAt == null)),
            )
            .lastOrNull
      : null;
  int _taskIndex = 0;
  int? _immediateRecallCorrect;
  ({String attemptId, String response})? _immediateRecallResponse;
  int get taskPosition => _taskIndex + 1;
  int get stepCount => plan.steps.length;
  double get progress => _execution?.progress ?? 0;
  int _attemptSerial = 0;
  CdtCapture? get cdtCapture =>
      _attempts.where((a) => a.cdtInput != null).lastOrNull?.cdtInput;

  /// 이번 검사에서 앱이 잰 선 잇기·회상 값(결과 화면 표시용).
  TmtBInput? get tmtBResult =>
      _attempts.where((a) => a.tmtBInput != null).lastOrNull?.tmtBInput;
  RecallInput? get recallResult =>
      _attempts.where((a) => a.recallInput != null).lastOrNull?.recallInput;
  ScreeningTaskType? get currentTask => currentAttempt?.type;
  int _generation = 0;
  bool _disposed = false;
  static int _serial = 0;
  void start() {
    final source = module;
    if (source is PictureStimulusSource && _stimulusLoad == null) {
      // Fetched once in the background; the picture task is not the first step.
      _stimulusLoad = (source as PictureStimulusSource)
          .loadPictureStimulus()
          .then((s) => _pictureStimulus = s, onError: (_) => null);
    }
    _invalidate();
    sessionId = 'local_${DateTime.now().microsecondsSinceEpoch}_${_serial++}';
    result = null;
    _motorOutcome = null;
    _attempts.clear();
    _immediateRecallCorrect = null;
    _taskIndex = 0;
    _execution = null;
    stage = SessionStage.collecting;
    if (!canStartPlan) {
      stage = SessionStage.error;
      analysisFailure = AnalysisFailure.unsupported;
      notifyListeners();
      return;
    }
    _execution = ScreeningExecution(
      plan,
      _sessionClock,
      delayProtocol: plan.delayProtocol,
    );
    _addAttempt(plan.steps.first.taskType);
    notifyListeners();
  }

  ScreeningStep? get currentStep => _execution?.current;

  void _addAttempt(ScreeningTaskType type) {
    if (_attempts.any(
      (a) => a.type == type && a.status == InputStatus.collecting,
    )) {
      return;
    }
    final attempt = TaskAttempt(
      id: '${sessionId}_${type.id}_${++_attemptSerial}',
      type: type,
      protocolId: currentStep!.protocolId,
    );
    _attempts.add(attempt);
    if (type == ScreeningTaskType.clockDrawing) {
      cdt = CdtDrawingController(
        attemptId: attempt.id,
        clock: cdtClockFactory?.call(),
        motor: _motorOutcome,
        motorCheck: true,
      );
    } else if (type == ScreeningTaskType.pictureDescription ||
        type == ScreeningTaskType.semanticFluency) {
      audio = audioFactory(
        AudioContext(
          sessionId: sessionId!,
          attemptId: attempt.id,
          stepId: currentStep!.stepId,
          phase: currentStep!.phase.name,
          protocol: type == ScreeningTaskType.pictureDescription
              ? (_pictureStimulus == null
                    ? pictureProtocol
                    : pictureProtocol.withPictureStimulus(_pictureStimulus!))
              : fluencyProtocol,
          clock: _SessionAudioClock(() => _execution!.elapsedMs),
        ),
      );
      audio!.addListener(_audioChanged);
    }
  }

  void _audioChanged() {
    final current = audio;
    if (_disposed || current == null) return;
    if (current.stage == AudioStage.interrupted &&
        stage == SessionStage.collecting) {
      interrupt();
      return;
    }
    if (current.stage == AudioStage.invalid && currentAttempt != null) {
      currentAttempt!.status = InputStatus.invalid;
    }
    notifyListeners();
  }

  Future<void> submitAudio(String expectedAttemptId) async {
    final collector = audio;
    final attempt = currentAttempt;
    final generation = _generation;
    if (collector == null ||
        attempt?.id != expectedAttemptId ||
        !collector.canSubmit) {
      return;
    }
    final capture = await collector.prepareSubmission();
    if (!_active(generation) ||
        audio != collector ||
        currentAttempt?.id != expectedAttemptId ||
        capture == null) {
      return;
    }
    if (capture.sessionId != sessionId ||
        capture.attemptId != expectedAttemptId ||
        capture.stepId != currentStep!.stepId ||
        capture.protocol.taskType != attempt!.type.id ||
        capture.protocol.id != attempt.protocolId) {
      interrupt();
      return;
    }
    collector.transferToSession();
    collector.removeListener(_audioChanged);
    attempt.audioInput = capture;
    _sessionAudio.add(collector);
    audio = null;
    // close releases recorder/player, but the transferred file remains owned by the session.
    unawaited(collector.close());
    _completeCurrent();
  }

  void restartAudio(String expectedAttemptId) {
    final collector = audio;
    final old = currentAttempt;
    if (collector == null ||
        old?.id != expectedAttemptId ||
        !collector.canRestart) {
      return;
    }
    old!.status = collector.stage == AudioStage.invalid
        ? InputStatus.invalid
        : InputStatus.interrupted;
    old.endedAt = DateTime.now().toUtc();
    old.steps.add(_execution!.currentReceipt(old.status)!);
    collector.removeListener(_audioChanged);
    _trackCleanup(
      collector.close().then((_) {
        if (collector.cleanupFailed) audioCleanupFailed = true;
        collector.dispose();
      }),
    );
    audio = null;
    _execution!.restartCurrent();
    _addAttempt(old.type);
    notifyListeners();
  }

  void handleLifecycle(AppLifecycleState state) {
    final current = audio;
    if (state == AppLifecycleState.resumed) {
      unawaited(current?.refreshPermission() ?? Future.value());
      return;
    }
    if (state == AppLifecycleState.inactive) {
      if (current?.requestingPermission == true) return;
      if (current?.isRecordingOperation == true ||
          current?.stage == AudioStage.submitting) {
        interrupt();
        return;
      }
      if (current != null) unawaited(current.stopPlayback());
    }
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached ||
            state == AppLifecycleState.hidden) &&
        (stage == SessionStage.collecting ||
            stage == SessionStage.processing)) {
      interrupt();
    }
  }

  void _trackCleanup(Future<void> work) {
    cleanup = Future.wait<void>([cleanup, work]).then((_) {});
  }

  void _completeCurrent() {
    final attempt = currentAttempt!;
    final step = currentStep!;
    final receipt = _execution!.complete(step.stepId);
    if (receipt == null) return;
    attempt.steps.add(receipt);
    if (!plan.steps
        .skip(_execution!.index)
        .any((s) => s.taskType == attempt.type)) {
      attempt.status = InputStatus.completed;
      attempt.endedAt = DateTime.now().toUtc();
    }
    if (attempt.type == ScreeningTaskType.delayedRecall &&
        delayedRecallTiming != null) {
      final timing = delayedRecallTiming!;
      attempt.delayTiming = {
        'learning_completed_elapsed_ms': timing.learningCompletedMs,
        'recall_started_elapsed_ms': timing.recallStartedMs,
        'actual_delay_ms': timing.actualDelayMs,
        'out_of_range': timing.outOfRange,
      };
    }
    _advanceAfterStep();
  }

  void _advanceAfterStep() {
    // 건너뛴 검사의 남은 단계(예: 지연 회상의 회상 단계)는 실행기가 함께 넘긴다.
    _taskIndex = _execution!.index;
    if (!_execution!.isComplete) {
      _addAttempt(plan.steps[_taskIndex].taskType);
      notifyListeners();
    } else {
      unawaited(_analyze());
    }
  }

  bool get canSkipCurrent =>
      stage == SessionStage.collecting &&
      currentAttempt != null &&
      !isExportingCdt &&
      audio?.stage != AudioStage.submitting;

  /// 지금 검사를 건너뛴다. 건너뛴 검사는 서버로 보내지 않고 결과에는 '미실시 · 건너뜀'으로 표시한다.
  void skipCurrent(String expectedStepId) {
    final attempt = currentAttempt;
    final step = currentStep;
    if (!canSkipCurrent ||
        attempt == null ||
        step == null ||
        step.stepId != expectedStepId) {
      return;
    }
    final drawing = cdt;
    if (drawing != null && attempt.type == ScreeningTaskType.clockDrawing) {
      drawing.interrupt();
      attempt.cdtDraft = drawing.snapshot();
      drawing.dispose();
      cdt = null;
      cdtExportFailed = false;
    }
    final collector = audio;
    if (collector != null) {
      collector.removeListener(_audioChanged);
      _trackCleanup(
        collector.close().then((_) {
          if (collector.cleanupFailed) audioCleanupFailed = true;
          collector.dispose();
        }),
      );
      audio = null;
    }
    final receipt = _execution!.skip(step.stepId);
    if (receipt == null) return;
    if (attempt.type == ScreeningTaskType.delayedRecall) {
      _immediateRecallCorrect = null;
      _immediateRecallResponse = null;
      attempt.recallDetail = null;
    }
    attempt.steps.add(receipt);
    attempt.status = InputStatus.skipped;
    attempt.endedAt = DateTime.now().toUtc();
    _advanceAfterStep();
  }

  void completeRecallLearning() {
    if (plan.collectsQ5 ||
        currentStep?.phase != ScreeningPhase.learning ||
        currentTask != ScreeningTaskType.delayedRecall) {
      return;
    }
    _completeCurrent();
  }

  void submitRecall(String attemptId, String stepId, String response) {
    final attempt = currentAttempt;
    final step = currentStep;
    if (!plan.collectsQ5 ||
        attempt == null ||
        attempt.id != attemptId ||
        attempt.type != ScreeningTaskType.delayedRecall ||
        step?.stepId != stepId) {
      return;
    }
    final correct = countDemoRecallWords(response);
    if (step!.phase == ScreeningPhase.learning) {
      _immediateRecallCorrect = correct;
      if (collectRecallDetail && RecallDetailInput.accepts(response)) {
        _immediateRecallResponse = (attemptId: attempt.id, response: response);
      }
    } else {
      final immediate = _immediateRecallCorrect;
      if (immediate == null) return;
      attempt.recallInput = RecallInput(immediate, correct);
      final saved = _immediateRecallResponse;
      if (saved != null &&
          saved.attemptId == attempt.id &&
          RecallDetailInput.accepts(response)) {
        attempt.recallDetail = RecallDetailInput(saved.response, response);
      }
      _immediateRecallCorrect = null;
      _immediateRecallResponse = null;
    }
    _completeCurrent();
  }

  void submitTmtB(String attemptId, TmtBInput input) {
    final attempt = currentAttempt;
    if (!plan.collectsQ5 ||
        attempt == null ||
        attempt.id != attemptId ||
        attempt.type != ScreeningTaskType.trailMakingB) {
      return;
    }
    attempt.tmtBInput = input;
    _completeCurrent();
  }

  bool startRecall() {
    if (currentStep?.phase != ScreeningPhase.recall ||
        delayedRecallTiming == null) {
      return false;
    }
    // Start is recorded once when the runner enters the recall step.
    return true;
  }

  void restartCdt(String expectedAttemptId) {
    if (currentTask != ScreeningTaskType.clockDrawing ||
        currentAttempt?.id != expectedAttemptId ||
        isExportingCdt) {
      return;
    }
    final old = currentAttempt!;
    // 조작 연습은 세션당 한 번: 다시 그려도 연습 결과와 떨림 보정을 이어간다.
    _motorOutcome = cdt!.motorOutcome ?? _motorOutcome;
    cdt!.interrupt();
    old.cdtDraft = cdt!.snapshot();
    old.status = InputStatus.interrupted;
    old.steps.add(_execution!.currentReceipt(InputStatus.interrupted)!);
    old.endedAt = DateTime.now().toUtc();
    cdt!.dispose();
    cdtExportFailed = false;
    _execution!.restartCurrent();
    _addAttempt(ScreeningTaskType.clockDrawing);
    notifyListeners();
  }

  Future<void> submitCdt(String expectedAttemptId) async {
    if (currentTask != ScreeningTaskType.clockDrawing ||
        currentAttempt?.id != expectedAttemptId ||
        isExportingCdt ||
        cdt?.canSubmit != true) {
      return;
    }
    final generation = _generation;
    final attempt = currentAttempt!;
    final drawing = cdt!.freezeForExport();
    isExportingCdt = true;
    cdtExportFailed = false;
    notifyListeners();
    try {
      final png = await cdtExporter.export(drawing);
      if (!_active(generation) || currentAttempt?.id != expectedAttemptId) {
        return;
      }
      final capture = CdtCapture(drawing: drawing, png: png);
      attempt.cdtDraft = drawing;
      attempt.cdtInput = capture;
      cdt!.dispose();
      cdt = null;
      isExportingCdt = false;
      _completeCurrent();
    } catch (_) {
      if (_active(generation) && currentAttempt?.id == expectedAttemptId) {
        isExportingCdt = false;
        cdtExportFailed = true;
        cdt!.resumeAfterExportFailure();
        notifyListeners();
      }
    }
  }

  Future<void> retry() async {
    if (guidelineLoading) return;
    if (!canStartPlan || _execution?.isComplete != true) return;
    if (stage != SessionStage.error &&
        !(stage == SessionStage.result &&
            result?.status == JobStatus.partial)) {
      return;
    }
    if (stage == SessionStage.error && !canRetryAnalysis) return;
    await _analyze();
  }

  Future<void> _analyze() async {
    final generation = _generation;
    stage = SessionStage.processing;
    analysisFailure = null;
    result = null;
    notifyListeners();
    try {
      var id = analysisId;
      if (id == null) {
        final input = _execution!.buildInput(sessionId!, _attempts);
        if (input.attempts.isEmpty) {
          // 모든 검사를 건너뛰었으면 서버에 보내지 않고 앱 안에서 '미평가' 결과를 만든다.
          result = _withSkipped(
            localNotEvaluatedResult(
              analysisId: 'local_${sessionId!}',
              sessionId: sessionId!,
              protocolId: plan.id,
            ),
          );
          stage = SessionStage.result;
          notifyListeners();
          return;
        }
        id = await module.submit(input);
        if (!_active(generation)) {
          unawaited(_cancelQuietly(id));
          return;
        }
        analysisId = id;
      }
      final deadline = DateTime.now().add(const Duration(seconds: 120));
      while (_active(generation)) {
        final snapshot = await module.getStatus(id);
        if (!_active(generation)) return;
        if (snapshot.status == JobStatus.queued ||
            snapshot.status == JobStatus.processing) {
          if (DateTime.now().isAfter(deadline)) {
            throw TimeoutException('Analysis timeout');
          }
          await Future<void>.delayed(const Duration(seconds: 1));
          continue;
        }
        if (snapshot.status == JobStatus.failed) {
          analysisFailure = AnalysisFailure.analysisFailed;
          stage = SessionStage.error;
          notifyListeners();
          return;
        }
        result = _withSkipped(snapshot);
        stage = snapshot.status == JobStatus.cancelled
            ? SessionStage.cancelled
            : SessionStage.result;
        notifyListeners();
        if (stage == SessionStage.result &&
            snapshot.guidelineStatus == 'pending') {
          unawaited(_watchGuideline(id, generation));
        }
        return;
      }
    } catch (error) {
      if (_active(generation)) {
        analysisFailure = mapAnalysisFailure(error);
        stage = SessionStage.error;
        notifyListeners();
      }
    }
  }

  /// 건너뛴 검사를 결과 목록에 '건너뜀'으로 넣는다. 서버·Mock 모듈과 관계없이 같은 표시가 된다.
  ScreeningResult _withSkipped(ScreeningResult r) {
    final skipped = _execution?.skippedTypes ?? const <ScreeningTaskType>{};
    if (skipped.isEmpty) return r;
    final byType = {for (final t in r.tasks) t.type: t};
    final tasks = <TaskResult>[
      for (final type in plan.taskTypes)
        if (byType[type] != null)
          byType[type]!
        else if (skipped.contains(type))
          TaskResult(
            type,
            _attempts.where((a) => a.type == type).lastOrNull?.id,
            TaskStatus.skipped,
            null,
            null,
            qualityFlags: const ['skipped_by_user'],
          ),
      ...r.tasks.where((t) => !plan.taskTypes.contains(t.type)),
    ];
    return ScreeningResult(
      analysisId: r.analysisId,
      analysisMode: r.analysisMode,
      q5Result: r.q5Result,
      status: r.status == JobStatus.succeeded ? JobStatus.partial : r.status,
      tasks: List.unmodifiable(tasks),
      domains: r.domains,
      guidelineStatus: r.guidelineStatus,
      guideline: r.guideline,
      sessionId: r.sessionId,
      protocolId: r.protocolId,
      recommendations: r.recommendations,
      guidelineErrorCode: r.guidelineErrorCode,
      resultRevision: r.resultRevision,
    );
  }

  bool _active(int generation) => !_disposed && generation == _generation;
  Future<void> _watchGuideline(String id, int generation) async {
    guidelineLoading = true;
    guidelineRefreshFailed = false;
    notifyListeners();
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    final expectedRevision = result?.resultRevision;
    try {
      while (_active(generation) && stage == SessionStage.result) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!_active(generation) || stage != SessionStage.result) return;
        final snapshot = await module.getStatus(id);
        if (!_active(generation) || stage != SessionStage.result) return;
        if (snapshot.status == JobStatus.cancelled) return;
        if (expectedRevision != null &&
            snapshot.resultRevision != expectedRevision) {
          throw StateError('Guideline result revision changed');
        }
        result = _withSkipped(snapshot);
        if (snapshot.guidelineStatus != 'pending') break;
        if (DateTime.now().isAfter(deadline)) {
          throw TimeoutException('Guideline timeout');
        }
      }
    } catch (_) {
      if (_active(generation)) guidelineRefreshFailed = true;
    } finally {
      if (_active(generation)) {
        guidelineLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> retryGuideline() async {
    if (!canRetryGuideline || guidelineLoading) return;
    final id = analysisId!;
    final generation = _generation;
    guidelineLoading = true;
    guidelineRefreshFailed = false;
    notifyListeners();
    try {
      await (module as GuidelineRetryModule).retryGuideline(id);
      if (!_active(generation)) return;
      await _watchGuideline(id, generation);
    } catch (_) {
      if (_active(generation)) {
        guidelineRefreshFailed = true;
        guidelineLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _cancelQuietly(String id) async {
    try {
      await module.cancel(id);
    } catch (_) {
      /* Best effort cancellation. */
    }
  }

  void _invalidate() {
    _generation++;
    _immediateRecallResponse = null;
    for (final attempt in _attempts) {
      attempt.recallDetail = null;
    }
    analysisFailure = null;
    guidelineLoading = false;
    guidelineRefreshFailed = false;
    final previousSession = sessionId;
    final fileLease =
        previousSession != null && module is SessionRequestLifecycle
        ? (module as SessionRequestLifecycle).releaseSession(previousSession)
        : Future<void>.value();
    _trackCleanup(fileLease);
    final oldAudio = audio;
    audio = null;
    if (oldAudio != null) {
      oldAudio.removeListener(_audioChanged);
      _trackCleanup(
        oldAudio.close().then((_) {
          if (oldAudio.cleanupFailed) audioCleanupFailed = true;
          oldAudio.dispose();
        }),
      );
    }
    final submitted = List<AudioCaptureController>.of(_sessionAudio);
    _sessionAudio.clear();
    for (final collector in submitted) {
      _trackCleanup(
        collector.close().then((_) async {
          await fileLease;
          try {
            if (!await collector.files.delete(collector.capture!.path)) {
              audioCleanupFailed = true;
            }
          } catch (_) {
            audioCleanupFailed = true;
          }
          collector.dispose();
        }),
      );
    }
    if (cdt != null) {
      cdt!.interrupt();
      if (_attempts.isNotEmpty) _attempts.last.cdtDraft = cdt!.snapshot();
      cdt!.dispose();
      cdt = null;
    }
    isExportingCdt = false;
    cdtExportFailed = false;
    final oldId = analysisId;
    analysisId = null;
    if (oldId != null) unawaited(_cancelQuietly(oldId));
  }

  void interrupt() {
    final activeAttempt = currentAttempt;
    final receipt = _execution?.currentReceipt(InputStatus.interrupted);
    if (activeAttempt != null && receipt != null) {
      activeAttempt.steps.add(receipt);
    }
    _invalidate();
    for (final attempt in _attempts.where(
      (a) => a.status == InputStatus.collecting,
    )) {
      attempt.status = InputStatus.interrupted;
      attempt.endedAt = DateTime.now().toUtc();
    }
    result = null;
    stage = SessionStage.cancelled;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidate();
    _attempts.clear();
    super.dispose();
  }
}

class _SessionAudioClock implements MonotonicClock {
  _SessionAudioClock(this.read);
  final int Function() read;
  @override
  int get elapsedMs => read();
}
