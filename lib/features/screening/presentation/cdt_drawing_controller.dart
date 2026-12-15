import 'package:flutter/foundation.dart';

import '../domain/cdt_input.dart';
import '../domain/motor_check.dart';

abstract class CdtClock {
  int get elapsedMs;
  void stop();
}

class StopwatchCdtClock implements CdtClock {
  final Stopwatch _watch = Stopwatch()..start();
  @override
  int get elapsedMs => _watch.elapsedMilliseconds;
  @override
  void stop() => _watch.stop();
}

/// 시계 그리기 화면의 단계. 연습(동그라미 → 직선)을 마치면 시계를 그린다.
enum CdtStage { practiceCircle, practiceLine, practiceRetry, drawing }

class CdtDrawingController extends ChangeNotifier {
  CdtDrawingController({
    required this.attemptId,
    this.protocol = const CdtProtocol(),
    CdtClock? clock,
    MotorOutcome? motor,
    bool motorCheck = false,
  }) : _clock = clock ?? StopwatchCdtClock(),
       _motor = motor,
       _smoothing = motor?.smoothing ?? false,
       stage = motor != null || !motorCheck
           ? CdtStage.drawing
           : CdtStage.practiceCircle;
  final String attemptId;
  final CdtProtocol protocol;
  final CdtClock _clock;
  final List<CdtStroke> _strokes = [];
  final Set<String> _qualityFlags = {};
  int? _pointer;
  int _lastElapsed = 0;
  bool _frozen = false;
  bool _closed = false;

  // ---- 조작 연습 ----
  CdtStage stage;
  MotorOutcome? _motor;
  bool _smoothing;
  int _practiceAttempts = 1;
  int? _practicePointer;
  final List<MotorPoint> _trace = [];
  TraceScore? _circle;
  final _fx = OneEuroFilter(), _fy = OneEuroFilter();

  /// 연습 결과(끝나기 전에는 null). 같은 세션의 다음 시도에 넘긴다.
  MotorOutcome? get motorOutcome => _motor;
  bool get smoothing => _smoothing;
  bool get practicing => stage != CdtStage.drawing;
  List<MotorPoint> get practiceTrace => List.unmodifiable(_trace);
  bool get canConfirmPractice =>
      !_closed &&
      _practicePointer == null &&
      _trace.length >= MotorPolicy.minPoints &&
      (stage == CdtStage.practiceCircle || stage == CdtStage.practiceLine);

  // 연습 안내선(논리 좌표 320×320 기준)
  double get guideCx => protocol.logicalWidth / 2;
  double get guideCy => protocol.logicalHeight / 2;
  double get guideRadius => protocol.logicalWidth * 0.34;
  (double, double, double, double) get guideLine => (
    protocol.logicalWidth * 0.12,
    protocol.logicalHeight / 2,
    protocol.logicalWidth * 0.88,
    protocol.logicalHeight / 2,
  );

  bool get hasActivePointer => _pointer != null;
  bool get hasDrawing =>
      _strokes.any((s) => s.status == CdtStrokeStatus.completed);
  bool get canSubmit =>
      !_closed &&
      !_frozen &&
      stage == CdtStage.drawing &&
      !hasActivePointer &&
      hasDrawing;
  List<CdtStroke> get strokes => List.unmodifiable(_strokes);

  int _elapsed() {
    final elapsed = _clock.elapsedMs;
    if (elapsed < 0) throw StateError('Invalid monotonic time');
    if (elapsed > _lastElapsed) _lastElapsed = elapsed;
    return _lastElapsed;
  }

  (double, double) _smooth(double x, double y, int t, {required bool start}) {
    if (!_smoothing) return (x, y);
    if (start) {
      _fx.reset();
      _fy.reset();
    }
    return (_fx.filter(x, t), _fy.filter(y, t));
  }

  /// 연습 영역 입력. 손가락 하나만 받는다.
  void practicePointer({
    required CdtPointerEvent event,
    required int pointerId,
    required double x,
    required double y,
  }) {
    if (_closed ||
        !(stage == CdtStage.practiceCircle || stage == CdtStage.practiceLine) ||
        !x.isFinite ||
        !y.isFinite) {
      return;
    }
    if (event == CdtPointerEvent.down) {
      if (_practicePointer != null) return;
      _practicePointer = pointerId;
      _trace.clear();
    } else if (_practicePointer != pointerId) {
      return;
    }
    final t = _elapsed();
    final (sx, sy) = _smooth(
      x.clamp(0, protocol.logicalWidth).toDouble(),
      y.clamp(0, protocol.logicalHeight).toDouble(),
      t,
      start: event == CdtPointerEvent.down,
    );
    if (event != CdtPointerEvent.cancel) _trace.add(MotorPoint(sx, sy, t));
    if (event == CdtPointerEvent.up || event == CdtPointerEvent.cancel) {
      _practicePointer = null;
      if (event == CdtPointerEvent.cancel) _trace.clear();
    }
    notifyListeners();
  }

  void clearPracticeTrace() {
    if (_closed || _practicePointer != null) return;
    _trace.clear();
    notifyListeners();
  }

  /// 지금 따라 그린 흔적을 확정한다. 동그라미 → 직선 → 판정.
  void confirmPractice() {
    if (!canConfirmPractice) return;
    if (stage == CdtStage.practiceCircle) {
      _circle = scoreCircleTrace(
        _trace,
        cx: guideCx,
        cy: guideCy,
        radius: guideRadius,
      );
      _trace.clear();
      stage = CdtStage.practiceLine;
      notifyListeners();
      return;
    }
    final (ax, ay, bx, by) = guideLine;
    final line = scoreLineTrace(_trace, ax: ax, ay: ay, bx: bx, by: by);
    _trace.clear();
    final passed =
        tracePasses(_circle!, circle: true) && tracePasses(line, circle: false);
    if (passed) {
      _finishPractice(
        _smoothing
            ? MotorCheckStatus.passedWithSmoothing
            : MotorCheckStatus.passed,
        line,
      );
    } else if (_practiceAttempts == 1) {
      _smoothing = true;
      stage = CdtStage.practiceRetry;
      notifyListeners();
    } else {
      _finishPractice(MotorCheckStatus.failed, line);
    }
  }

  /// 첫 연습이 어려웠을 때: 떨림 보정을 켜고 한 번 더.
  void retryPractice() {
    if (_closed || stage != CdtStage.practiceRetry) return;
    _practiceAttempts = 2;
    _circle = null;
    _trace.clear();
    stage = CdtStage.practiceCircle;
    notifyListeners();
  }

  void skipPractice() {
    if (_closed || stage == CdtStage.drawing || _practicePointer != null) {
      return;
    }
    _trace.clear();
    _finishPractice(MotorCheckStatus.skipped, null);
  }

  void _finishPractice(MotorCheckStatus status, TraceScore? line) {
    _motor = MotorOutcome(
      status: status,
      attempts: _practiceAttempts,
      circle: status == MotorCheckStatus.skipped ? null : _circle,
      line: line,
    );
    _smoothing = _motor!.smoothing;
    stage = CdtStage.drawing;
    notifyListeners();
  }

  void pointer({
    required CdtPointerEvent event,
    required int pointerId,
    required double x,
    required double y,
    double? pressure,
  }) {
    if (_closed ||
        _frozen ||
        stage != CdtStage.drawing ||
        !x.isFinite ||
        !y.isFinite) {
      return;
    }
    if (event == CdtPointerEvent.down) {
      if (_pointer != null ||
          x < 0 ||
          x > protocol.logicalWidth ||
          y < 0 ||
          y > protocol.logicalHeight) {
        return;
      }
      _pointer = pointerId;
      _strokes.add(
        CdtStroke(
          id: '${attemptId}_stroke_${_strokes.length + 1}',
          status: CdtStrokeStatus.collecting,
          points: const [],
        ),
      );
    } else if (_pointer != pointerId) {
      return;
    }
    final elapsed = _elapsed();
    final (sx, sy) = _smooth(
      x,
      y,
      elapsed,
      start: event == CdtPointerEvent.down,
    );
    final point = CdtPoint(
      x: (sx / protocol.logicalWidth).clamp(0, 1),
      y: (sy / protocol.logicalHeight).clamp(0, 1),
      elapsedMs: elapsed,
      event: event,
      pressure: pressure != null && pressure.isFinite
          ? pressure.clamp(0, 1)
          : null,
    );
    final stroke = _strokes.last;
    final status = switch (event) {
      CdtPointerEvent.up => CdtStrokeStatus.completed,
      CdtPointerEvent.cancel => CdtStrokeStatus.cancelled,
      _ => CdtStrokeStatus.collecting,
    };
    _strokes[_strokes.length - 1] = CdtStroke(
      id: stroke.id,
      status: status,
      points: [...stroke.points, point],
    );
    if (event == CdtPointerEvent.up || event == CdtPointerEvent.cancel) {
      _pointer = null;
    }
    if (event == CdtPointerEvent.cancel) _qualityFlags.add('pointer_cancelled');
    notifyListeners();
  }

  CdtDrawingSnapshot snapshot() => CdtDrawingSnapshot(
    attemptId: attemptId,
    protocol: protocol,
    durationMs: _elapsed(),
    strokes: _strokes,
    qualityFlags: [...?_motor?.qualityFlags, ..._qualityFlags],
    motorCheck: _motor?.toJson(),
  );
  CdtDrawingSnapshot freezeForExport() {
    if (!canSubmit) throw StateError('Drawing is empty or unfinished');
    final drawing = snapshot();
    _frozen = true;
    notifyListeners();
    return drawing;
  }

  void resumeAfterExportFailure() {
    if (_closed) return;
    _frozen = false;
    notifyListeners();
  }

  void interrupt() {
    if (_closed) return;
    if (_pointer != null) {
      final point = _strokes.last.points.last;
      pointer(
        event: CdtPointerEvent.cancel,
        pointerId: _pointer!,
        x: point.x * protocol.logicalWidth,
        y: point.y * protocol.logicalHeight,
      );
    }
    _practicePointer = null;
    _qualityFlags.add('attempt_interrupted');
    _closed = true;
    _clock.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _clock.stop();
    super.dispose();
  }
}
