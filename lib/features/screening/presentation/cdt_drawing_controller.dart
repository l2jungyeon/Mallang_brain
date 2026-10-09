import 'package:flutter/foundation.dart';

import '../domain/cdt_input.dart';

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

class CdtDrawingController extends ChangeNotifier {
  CdtDrawingController({
    required this.attemptId,
    this.protocol = const CdtProtocol(),
    CdtClock? clock,
  }) : _clock = clock ?? StopwatchCdtClock();
  final String attemptId;
  final CdtProtocol protocol;
  final CdtClock _clock;
  final List<CdtStroke> _strokes = [];
  final Set<String> _qualityFlags = {'demo_protocol'};
  int? _pointer;
  int _lastElapsed = 0;
  bool _frozen = false;
  bool _closed = false;
  bool get hasActivePointer => _pointer != null;
  bool get hasDrawing =>
      _strokes.any((s) => s.status == CdtStrokeStatus.completed);
  bool get canSubmit => !_closed && !_frozen && !hasActivePointer && hasDrawing;
  List<CdtStroke> get strokes => List.unmodifiable(_strokes);

  int _elapsed() {
    final elapsed = _clock.elapsedMs;
    if (elapsed < 0) throw StateError('Invalid monotonic time');
    if (elapsed > _lastElapsed) _lastElapsed = elapsed;
    return _lastElapsed;
  }

  void pointer({
    required CdtPointerEvent event,
    required int pointerId,
    required double x,
    required double y,
    double? pressure,
  }) {
    if (_closed || _frozen || !x.isFinite || !y.isFinite) return;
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
    final point = CdtPoint(
      x: (x / protocol.logicalWidth).clamp(0, 1),
      y: (y / protocol.logicalHeight).clamp(0, 1),
      elapsedMs: _elapsed(),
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
    qualityFlags: _qualityFlags.toList(),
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
