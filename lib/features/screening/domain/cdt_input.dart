import 'dart:convert';
import 'dart:typed_data';

/// 시계 그리기 지시·그림판 설정. NHATS 방식처럼 숫자와 '11시 10분' 바늘을 그리게 한다.
/// 앱 손가락 입력은 학습 자료(종이 스캔)와 다르므로 임상 채점 기준을 그대로 옮긴 것은 아니다.
class CdtProtocol {
  const CdtProtocol();
  final String id = 'cdt_1110_v1';
  final String instruction = '시계를 그리고 숫자를 모두 넣은 뒤, 바늘이 11시 10분을 가리키게 그려 주세요.';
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
    this.motorCheck,
  }) : strokes = List.unmodifiable(strokes),
       qualityFlags = List.unmodifiable(qualityFlags);
  final String attemptId;
  final CdtProtocol protocol;
  final int durationMs;
  final List<CdtStroke> strokes;
  final List<String> qualityFlags;

  /// 그리기 전 조작 연습 결과(motor_check.dart). 건너뛰었거나 없으면 null.
  final Map<String, Object?>? motorCheck;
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
    'motor_check': ?motorCheck,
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
