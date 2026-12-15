import 'dart:typed_data';

import 'package:mallang_brain/features/screening/data/cdt_png_exporter.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_drawing_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

class ManualCdtClock implements CdtClock {
  int now = 0;
  bool stopped = false;
  @override
  int get elapsedMs => now;
  @override
  void stop() => stopped = true;
}

void drawLine(CdtDrawingController drawing) {
  // 검사 흐름의 손가락 연습은 motor_check_test 에서 확인한다. 여기서는 건너뛴다.
  drawing.skipPractice();
  drawing.pointer(event: CdtPointerEvent.down, pointerId: 1, x: 40, y: 80);
  drawing.pointer(event: CdtPointerEvent.move, pointerId: 1, x: 160, y: 80);
  drawing.pointer(event: CdtPointerEvent.up, pointerId: 1, x: 280, y: 80);
}

Future<Uint8List> samplePng() async {
  final drawing = CdtDrawingController(
    attemptId: 'synthetic_test_attempt',
    clock: ManualCdtClock(),
  );
  drawLine(drawing);
  try {
    return await const PngCdtExporter().export(drawing.freezeForExport());
  } finally {
    drawing.dispose();
  }
}

class FakeCdtExporter implements CdtExporter {
  FakeCdtExporter(this.png);
  final Uint8List png;
  int calls = 0;
  bool fail = false;
  @override
  Future<Uint8List> export(CdtDrawingSnapshot drawing) async {
    calls++;
    if (fail) throw StateError('Synthetic export failure');
    return png;
  }
}

Future<void> completeClock(ScreeningController controller) async {
  drawLine(controller.cdt!);
  await controller.submitCdt(controller.currentAttempt!.id);
}
