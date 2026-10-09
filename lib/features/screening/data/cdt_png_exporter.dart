import 'dart:typed_data';
import 'dart:ui' as ui;

import '../domain/cdt_input.dart';

abstract class CdtExporter {
  Future<Uint8List> export(CdtDrawingSnapshot drawing);
}

/// Both the visible canvas and PNG use this exact rendering routine.
void paintCdt(
  ui.Canvas canvas,
  ui.Size size,
  List<CdtStroke> strokes,
  CdtProtocol protocol,
) {
  canvas.save();
  canvas.clipRect(ui.Offset.zero & size);
  canvas.drawRect(
    ui.Offset.zero & size,
    ui.Paint()..color = ui.Color(protocol.backgroundArgb),
  );
  final ink = ui.Paint()
    ..color = ui.Color(protocol.inkArgb)
    ..strokeWidth = protocol.strokeWidth * size.width / protocol.logicalWidth
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round
    ..style = ui.PaintingStyle.stroke;
  for (final stroke in strokes) {
    if (stroke.status == CdtStrokeStatus.cancelled || stroke.points.isEmpty) {
      continue;
    }
    final points = stroke.points;
    if (points.every((p) => p.x == points.first.x && p.y == points.first.y)) {
      canvas.drawCircle(
        ui.Offset(points.first.x * size.width, points.first.y * size.height),
        ink.strokeWidth / 2,
        ui.Paint()..color = ink.color,
      );
    } else {
      final path = ui.Path()
        ..moveTo(points.first.x * size.width, points.first.y * size.height);
      for (final point in points.skip(1)) {
        path.lineTo(point.x * size.width, point.y * size.height);
      }
      canvas.drawPath(path, ink);
    }
  }
  canvas.restore();
}

class PngCdtExporter implements CdtExporter {
  const PngCdtExporter();
  @override
  Future<Uint8List> export(CdtDrawingSnapshot drawing) async {
    if (!drawing.hasDrawing ||
        drawing.strokes.any((s) => s.status == CdtStrokeStatus.collecting)) {
      throw StateError('Cannot export empty or unfinished drawing');
    }
    final protocol = drawing.protocol;
    final recorder = ui.PictureRecorder();
    paintCdt(
      ui.Canvas(recorder),
      ui.Size(
        protocol.exportWidth.toDouble(),
        protocol.exportHeight.toDouble(),
      ),
      drawing.strokes,
      protocol,
    );
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(
        protocol.exportWidth,
        protocol.exportHeight,
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNG encoding failed');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }
}
