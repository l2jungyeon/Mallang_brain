import 'dart:convert';
import 'dart:typed_data';

/// A drawing/export configuration, not a clinical scoring protocol.
class CdtProtocol {
  const CdtProtocol();
  final String id = 'demo_cdt_v1';
  final String instruction = '원과 숫자, 바늘을 넣어 시계를 자유롭게 그려주세요. 지정 시각은 정하지 않습니다.';
  final double logicalWidth = 320;
  final double logicalHeight = 320;
  final int exportWidth = 640;
  final int exportHeight = 640;
  final double strokeWidth = 3;
  final int backgroundArgb = 0xffffffff;
  final int inkArgb = 0xff111111;
}

enum CdtPointerEvent { down, move, up, cancel }

enum CdtStrokeStatus { collecting, completed, cancelled }

class CdtPoint {
  CdtPoint({
    required this.x,
    required this.y,
    required this.elapsedMs,
    required this.event,
    this.pressure,
  }) {
    if (!x.isFinite ||
        !y.isFinite ||
        x < 0 ||
        x > 1 ||
        y < 0 ||
        y > 1 ||
        elapsedMs < 0 ||
        (pressure != null &&
            (!pressure!.isFinite || pressure! < 0 || pressure! > 1))) {
      throw const FormatException('Invalid drawing point');
    }
  }
  final double x;
  final double y;
  final int elapsedMs;
  final CdtPointerEvent event;
  final double? pressure;
  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'elapsed_ms': elapsedMs,
    'event': event.name,
    if (pressure != null) 'pressure': pressure,
  };
}

class CdtStroke {
  CdtStroke({
    required this.id,
    required this.status,
    required List<CdtPoint> points,
  }) : points = List.unmodifiable(points);
  final String id;
  final CdtStrokeStatus status;
  final List<CdtPoint> points;
  Map<String, Object?> toJson() => {
    'stroke_id': id,
    'status': status.name,
    'points': points.map((p) => p.toJson()).toList(),
  };
}

class CdtDrawingSnapshot {
  CdtDrawingSnapshot({
    required this.attemptId,
    required this.protocol,
    required this.durationMs,
    required List<CdtStroke> strokes,
    required List<String> qualityFlags,
  }) : strokes = List.unmodifiable(strokes),
       qualityFlags = List.unmodifiable(qualityFlags);
  final String attemptId;
  final CdtProtocol protocol;
  final int durationMs;
  final List<CdtStroke> strokes;
  final List<String> qualityFlags;
  bool get hasDrawing => strokes.any(
    (s) => s.status == CdtStrokeStatus.completed && s.points.isNotEmpty,
  );
  Map<String, Object?> get metadata => {
    'schema_version': '1.0',
    'attempt_id': attemptId,
    'protocol_id': protocol.id,
    'task_type': 'clock_drawing',
    'duration_ms': durationMs,
    'canvas': {
      'logical_width': protocol.logicalWidth,
      'logical_height': protocol.logicalHeight,
      'export_width': protocol.exportWidth,
      'export_height': protocol.exportHeight,
      'background_argb': protocol.backgroundArgb,
      'ink_argb': protocol.inkArgb,
      'stroke_width_logical': protocol.strokeWidth,
    },
    'coordinate_space': 'normalized_0_1',
    'timestamp_origin': 'task_start_monotonic_ms',
    'quality_flags': qualityFlags,
  };
  String get strokesJson => jsonEncode({
    ...metadata,
    'strokes': strokes.map((s) => s.toJson()).toList(),
  });
}

/// PNG and the immutable stroke snapshot share one attempt ID.
class CdtCapture {
  CdtCapture({required this.drawing, required Uint8List png})
    : png = Uint8List.fromList(png).asUnmodifiableView() {
    if (!drawing.hasDrawing ||
        png.length < 24 ||
        !List.generate(8, (i) => png[i]).everyIndexedPngSignature ||
        ByteData.sublistView(png).getUint32(16) !=
            drawing.protocol.exportWidth ||
        ByteData.sublistView(png).getUint32(20) !=
            drawing.protocol.exportHeight) {
      throw const FormatException('Empty drawing or invalid PNG export');
    }
  }
  final CdtDrawingSnapshot drawing;
  final Uint8List png;
  String get attemptId => drawing.attemptId;
  String get strokesJson => drawing.strokesJson;
}

extension on List<int> {
  bool get everyIndexedPngSignature {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    for (var i = 0; i < signature.length; i++) {
      if (this[i] != signature[i]) return false;
    }
    return true;
  }
}
