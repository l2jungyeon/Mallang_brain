import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models.dart';
import '../domain/screening_module.dart';
import '../domain/cdt_input.dart';
import '../data/cdt_png_exporter.dart';
import 'cdt_drawing_controller.dart';
import '../domain/screening_plan.dart';

enum SessionStage { idle, collecting, processing, result, error, cancelled }

class ScreeningController extends ChangeNotifier {
  ScreeningController(
    this.module, {
    this.cdtExporter = const PngCdtExporter(),
    this.cdtClockFactory,
    this.plan = defaultScreeningPlan,
    MonotonicClock? sessionClock,
  }) : _sessionClock = sessionClock ?? StopwatchMonotonicClock();
  final ScreeningModule module;
  final CdtExporter cdtExporter;
  final CdtClock Function()? cdtClockFactory;
  final ScreeningPlan plan;
  final MonotonicClock _sessionClock;
  ScreeningExecution? _execution;
  DelayedRecallTiming? get delayedRecallTiming => _execution?.timing;
  ScreeningPlanValidation get planValidation => validateScreeningPlan(plan);
  bool get canStartPlan => planValidation.canStart;
  List<ScreeningStep> get steps => plan.steps;
  CdtDrawingController? cdt;
  bool isExportingCdt = false;
  bool cdtExportFailed = false;
  SessionStage stage = SessionStage.idle;
  String? sessionId;
  String? analysisId;
  ScreeningResult? result;
  final List<TaskAttempt> _attempts = [];
  List<TaskAttempt> get attempts => List.unmodifiable(_attempts);
  TaskAttempt? get currentAttempt =>
      stage == SessionStage.collecting && currentStep != null
      ? _attempts
            .where(
              (a) =>
                  a.type == currentStep!.taskType &&
                  a.status == InputStatus.collecting,
            )
            .lastOrNull
      : null;
  int _taskIndex = 0;
  int get taskPosition => _taskIndex + 1;
  int get stepCount => plan.steps.length;
  double get progress => _execution?.progress ?? 0;
  int _attemptSerial = 0;
  CdtCapture? get cdtCapture =>
      _attempts.where((a) => a.cdtInput != null).lastOrNull?.cdtInput;
  ScreeningTaskType? get currentTask => currentAttempt?.type;
  int _generation = 0;
  bool _disposed = false;
  static int _serial = 0;
  void start() {
    _invalidate();
    sessionId = 'local_${DateTime.now().microsecondsSinceEpoch}_${_serial++}';
    result = null;
    _attempts.clear();
    _taskIndex = 0;
    _execution = null;
    stage = SessionStage.collecting;
    if (!canStartPlan) {
      stage = SessionStage.error;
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
      );
    }
  }

  // Pass the rendered task so a stale second tap cannot finish the next task.
  void completeDemo(ScreeningTaskType expected, {String? expectedStepId}) {
    if (currentTask != expected ||
        expected == ScreeningTaskType.clockDrawing ||
        currentStep?.phase != ScreeningPhase.single ||
        (expectedStepId != null && currentStep?.stepId != expectedStepId)) {
      return;
    }
    _completeCurrent();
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
    _taskIndex++;
    if (_taskIndex < plan.steps.length) {
      _addAttempt(plan.steps[_taskIndex].taskType);
      notifyListeners();
    } else {
      unawaited(_analyze());
    }
  }

  void completeRecallLearning() {
    if (currentStep?.phase != ScreeningPhase.learning ||
        currentTask != ScreeningTaskType.delayedRecall) {
      return;
    }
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
    if (!canStartPlan || _execution?.isComplete != true) return;
    if (stage != SessionStage.error &&
        !(stage == SessionStage.result &&
            result?.status == JobStatus.partial)) {
      return;
    }
    await _analyze();
  }

  Future<void> _analyze() async {
    final generation = _generation;
    stage = SessionStage.processing;
    result = null;
    notifyListeners();
    try {
      var id = analysisId;
      if (id == null) {
        id = await module.submit(_execution!.buildInput(sessionId!, _attempts));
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
          throw StateError('Analysis failed');
        }
        result = snapshot;
        stage = snapshot.status == JobStatus.cancelled
            ? SessionStage.cancelled
            : SessionStage.result;
        notifyListeners();
        return;
      }
    } catch (_) {
      if (_active(generation)) {
        stage = SessionStage.error;
        notifyListeners();
      }
    }
  }

  bool _active(int generation) => !_disposed && generation == _generation;
  Future<void> _cancelQuietly(String id) async {
    try {
      await module.cancel(id);
    } catch (_) {
      /* Best effort cancellation. */
    }
  }

  void _invalidate() {
    _generation++;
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
