import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models.dart';
import '../domain/screening_module.dart';
import '../domain/cdt_input.dart';
import '../data/cdt_png_exporter.dart';
import 'cdt_drawing_controller.dart';

enum SessionStage { idle, collecting, processing, result, error, cancelled }

class ScreeningController extends ChangeNotifier {
  ScreeningController(
    this.module, {
    this.cdtExporter = const PngCdtExporter(),
    this.cdtClockFactory,
  });
  final ScreeningModule module;
  final CdtExporter cdtExporter;
  final CdtClock Function()? cdtClockFactory;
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
      stage == SessionStage.collecting ? _attempts.last : null;
  int _taskIndex = 0;
  int get taskPosition => _taskIndex + 1;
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
    stage = SessionStage.collecting;
    _addAttempt(ScreeningTaskType.values.first);
    notifyListeners();
  }

  void _addAttempt(ScreeningTaskType type) {
    final attempt = TaskAttempt(
      id: '${sessionId}_${type.id}_${++_attemptSerial}',
      type: type,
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
  void completeDemo(ScreeningTaskType expected) {
    if (currentTask != expected || expected == ScreeningTaskType.clockDrawing) {
      return;
    }
    _completeCurrent();
  }

  void _completeCurrent() {
    final attempt = _attempts.last;
    attempt.status = InputStatus.completed;
    attempt.endedAt = DateTime.now().toUtc();
    _taskIndex++;
    if (_taskIndex < ScreeningTaskType.values.length) {
      _addAttempt(ScreeningTaskType.values[_taskIndex]);
      notifyListeners();
    } else {
      unawaited(_analyze());
    }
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
    old.endedAt = DateTime.now().toUtc();
    cdt!.dispose();
    cdtExportFailed = false;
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
        id = await module.submit(
          SessionInput(
            sessionId!,
            _attempts.where((a) => a.status == InputStatus.completed).toList(),
          ),
        );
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
    _invalidate();
    if (_attempts.isNotEmpty &&
        _attempts.last.status == InputStatus.collecting) {
      _attempts.last.status = InputStatus.interrupted;
      _attempts.last.endedAt = DateTime.now().toUtc();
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
