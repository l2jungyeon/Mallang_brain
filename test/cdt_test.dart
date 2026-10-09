import 'audio_test_support.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/features/screening/data/cdt_png_exporter.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';
import 'package:mallang_brain/features/screening/domain/screening_module.dart';
import 'package:mallang_brain/features/screening/presentation/cdt_drawing_controller.dart';
import 'package:mallang_brain/features/screening/presentation/screening_controller.dart';

import 'cdt_test_support.dart';

class RecordingModule implements ScreeningModule {
  SessionInput? input;
  @override
  Future<String> submit(SessionInput input) async {
    this.input = input;
    return input.sessionId;
  }

  @override
  Future<ScreeningResult> getStatus(String id) async =>
      throw StateError('Synthetic analysis failure');
  @override
  Future<void> cancel(String id) async {}
}

class DelayedExporter implements CdtExporter {
  final response = Completer<Uint8List>();
  int calls = 0;
  @override
  Future<Uint8List> export(CdtDrawingSnapshot drawing) {
    calls++;
    return response.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async {
    png = await samplePng();
  });
  test(
    'normalized pointer events, monotonic times and immutable JSON metadata',
    () {
      final clock = ManualCdtClock();
      final d = CdtDrawingController(attemptId: 'attempt_1', clock: clock);
      addTearDown(d.dispose);
      clock.now = 10;
      d.pointer(
        event: CdtPointerEvent.down,
        pointerId: 1,
        x: 80,
        y: 160,
        pressure: .5,
      );
      clock.now = 5;
      d.pointer(event: CdtPointerEvent.move, pointerId: 1, x: 400, y: -20);
      clock.now = 40;
      d.pointer(event: CdtPointerEvent.up, pointerId: 1, x: 160, y: 240);
      clock.now = 60;
      final snapshot = d.freezeForExport();
      expect(snapshot.strokes.single.points.map((p) => p.elapsedMs), [
        10,
        10,
        40,
      ]);
      expect(snapshot.strokes.single.points.first.x, .25);
      expect(snapshot.strokes.single.points.first.y, .5);
      expect(snapshot.strokes.single.points[1].x, 1);
      expect(snapshot.strokes.single.points[1].y, 0);
      final json = jsonDecode(snapshot.strokesJson) as Map;
      expect(json['attempt_id'], 'attempt_1');
      expect(json['duration_ms'], 60);
      expect(json['canvas']['logical_width'], 320);
      expect(json['canvas']['export_width'], 640);
      expect(json['timestamp_origin'], 'task_start_monotonic_ms');
      expect(json['strokes'][0]['points'].map((p) => p['event']), [
        'down',
        'move',
        'up',
      ]);
      drawLine(d);
      expect(d.strokes.length, 1); // Frozen until export finishes.
      expect(() => snapshot.strokes.clear(), throwsUnsupportedError);
    },
  );
  test('empty, unfinished, stray and multi-pointer inputs cannot become valid drawing', () {
    final d = CdtDrawingController(
      attemptId: 'attempt_2',
      clock: ManualCdtClock(),
    );
    addTearDown(d.dispose);
    expect(() => d.freezeForExport(), throwsStateError);
    d.pointer(event: CdtPointerEvent.move, pointerId: 2, x: 1, y: 1);
    d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: double.nan, y: 1);
    d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: -1, y: 1);
    expect(d.strokes, isEmpty);
    d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: 10, y: 10);
    d.pointer(event: CdtPointerEvent.down, pointerId: 2, x: 20, y: 20);
    d.pointer(event: CdtPointerEvent.up, pointerId: 2, x: 20, y: 20);
    expect(d.canSubmit, isFalse);
    expect(d.strokes.length, 1);
    expect(() => d.freezeForExport(), throwsStateError);
    d.pointer(event: CdtPointerEvent.cancel, pointerId: 1, x: 30, y: 30);
    expect(d.hasActivePointer, isFalse);
    expect(d.hasDrawing, isFalse);
    expect(d.strokes.single.points.last.event, CdtPointerEvent.cancel);
    expect(d.snapshot().qualityFlags, contains('pointer_cancelled'));
    expect(
      () => CdtPoint(
        x: double.infinity,
        y: 0,
        elapsedMs: 0,
        event: CdtPointerEvent.down,
      ),
      throwsFormatException,
    );
    expect(
      () => CdtPoint(x: 0, y: 0, elapsedMs: -1, event: CdtPointerEvent.down),
      throwsFormatException,
    );
    expect(
      () => CdtPoint(
        x: 0,
        y: 0,
        elapsedMs: 1,
        event: CdtPointerEvent.down,
        pressure: double.nan,
      ),
      throwsFormatException,
    );
  });
  test('interrupt closes an active stroke and stops input/time', () {
    final clock = ManualCdtClock();
    final d = CdtDrawingController(attemptId: 'attempt_3', clock: clock);
    addTearDown(d.dispose);
    d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: 10, y: 10);
    clock.now = 20;
    d.interrupt();
    expect(clock.stopped, isTrue);
    expect(d.strokes.single.status, CdtStrokeStatus.cancelled);
    expect(d.snapshot().qualityFlags, contains('attempt_interrupted'));
    drawLine(d);
    expect(d.strokes.length, 1);
    expect(d.canSubmit, isFalse);
  });
  test('PNG decodes at correct dimensions and pixels match completed strokes only', () async {
    final clock = ManualCdtClock();
    final d = CdtDrawingController(
      attemptId: 'synthetic_preview',
      clock: clock,
    );
    addTearDown(d.dispose);
    drawLine(d);
    clock.now = 50;
    d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: 80, y: 160);
    clock.now = 100;
    d.pointer(event: CdtPointerEvent.cancel, pointerId: 1, x: 240, y: 160);
    clock.now = 120;
    final snapshot = d.freezeForExport();
    final bytes = await const PngCdtExporter().export(snapshot);
    final capture = CdtCapture(drawing: snapshot, png: bytes);
    expect(capture.attemptId, jsonDecode(capture.strokesJson)['attempt_id']);
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    try {
      expect(image.width, 640);
      expect(image.height, 640);
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int red(int x, int y) => pixels.getUint8((y * image.width + x) * 4);
      expect(red(320, 160), lessThan(32)); // y=.25 completed line.
      expect(red(320, 320), 255); // Cancelled y=.5 line is omitted.
      expect(red(320, 500), 255); // White background.
    } finally {
      image.dispose();
      codec.dispose();
    }
    // This artifact contains a synthetic test line only, never app/user input.
    final dir = Directory('build/cdt_preview')..createSync(recursive: true);
    File('${dir.path}/synthetic.png').writeAsBytesSync(bytes);
    File('${dir.path}/synthetic.strokes.json')
        .writeAsStringSync(capture.strokesJson);
  });
  test(
    'single tap produces a visible dot; blank or malformed export is rejected',
    () async {
      final d = CdtDrawingController(attemptId: 'dot', clock: ManualCdtClock());
      addTearDown(d.dispose);
      await expectLater(
        const PngCdtExporter().export(d.snapshot()),
        throwsStateError,
      );
      d.pointer(event: CdtPointerEvent.down, pointerId: 1, x: 160, y: 160);
      d.pointer(event: CdtPointerEvent.up, pointerId: 1, x: 160, y: 160);
      final snapshot = d.freezeForExport();
      expect(
        () => CdtCapture(drawing: snapshot, png: Uint8List(0)),
        throwsFormatException,
      );
      final bytes = await const PngCdtExporter().export(snapshot);
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      try {
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        expect(pixels.getUint8((320 * 640 + 320) * 4), lessThan(32));
      } finally {
        image.dispose();
        codec.dispose();
      }
    },
  );
  test('redraw records old attempt, resets time and analysis receives only latest completed input', () async {
    final module = RecordingModule();
    final clocks = <ManualCdtClock>[];
    final c = ScreeningController(
      module,
      audioFactory: fakeAudioController,
      cdtExporter: FakeCdtExporter(png),
      cdtClockFactory: () {
        final clock = ManualCdtClock();
        clocks.add(clock);
        return clock;
      },
    );
    addTearDown(c.dispose);
    c.start();
    final oldId = c.currentAttempt!.id;
    final oldClock = clocks.single;
    oldClock.now = 80;
    drawLine(c.cdt!);
    c.restartCdt(oldId);
    c.restartCdt(oldId);
    expect(c.attempts.length, 2);
    expect(c.attempts.first.status, InputStatus.interrupted);
    expect(c.attempts.first.cdtDraft!.strokes.length, 1);
    expect(oldClock.stopped, isTrue);
    expect(c.currentAttempt!.id, isNot(oldId));
    expect(c.taskPosition, 1);
    expect(c.cdt!.snapshot().durationMs, 0);
    expect(c.cdt!.hasDrawing, isFalse);
    await c.submitCdt(c.currentAttempt!.id);
    expect(c.currentTask, ScreeningTaskType.clockDrawing);
    clocks.last.now = 30;
    await completeClock(c);
    final capture = c.cdtCapture!;
    expect(capture.drawing.durationMs, 30);
    expect(capture.attemptId, c.attempts[1].id);
    expect(capture.png, isNotEmpty);
    await completeAudio(c);
    await completeAudio(c);
    await Future<void>.delayed(Duration.zero);
    expect(module.input!.attempts.length, 3);
    expect(module.input!.attempts.first.id, capture.attemptId);
    expect(module.input!.attempts.any((a) => a.id == oldId), isFalse);
    c.start();
    expect(c.cdtCapture, isNull);
    expect(c.attempts.length, 1);
  });
  test('export failure preserves drawing; retry advances once and releases collector', () async {
    final exporter = FakeCdtExporter(png)..fail = true;
    final c = ScreeningController(
      RecordingModule(),
      audioFactory: fakeAudioController,
      cdtExporter: exporter,
    );
    addTearDown(c.dispose);
    c.start();
    drawLine(c.cdt!);
    final id = c.currentAttempt!.id;
    await c.submitCdt(id);
    expect(c.cdtExportFailed, isTrue);
    expect(c.cdtCapture, isNull);
    expect(c.currentTask, ScreeningTaskType.clockDrawing);
    expect(c.cdt!.canSubmit, isTrue);
    exporter.fail = false;
    final pending = c.submitCdt(id);
    await c.submitCdt(id);
    await pending;
    expect(exporter.calls, 2);
    expect(c.currentTask, ScreeningTaskType.pictureDescription);
    expect(c.cdtCapture!.attemptId, id);
    expect(c.cdt, isNull);
  });
  test(
    'late export after cancellation or dispose cannot complete a new attempt',
    () async {
      for (final dispose in [false, true]) {
        final exporter = DelayedExporter();
        final c = ScreeningController(
          RecordingModule(),
          audioFactory: fakeAudioController,
          cdtExporter: exporter,
        )..start();
        drawLine(c.cdt!);
        final id = c.currentAttempt!.id;
        final pending = c.submitCdt(id);
        await c.submitCdt(id);
        expect(exporter.calls, 1);
        expect(c.isExportingCdt, isTrue);
        if (dispose) {
          c.dispose();
        } else {
          c.interrupt();
          c.start();
        }
        exporter.response.complete(png);
        await pending;
        expect(c.cdtCapture, isNull);
        if (!dispose) {
          expect(c.currentTask, ScreeningTaskType.clockDrawing);
          c.dispose();
        }
      }
    },
  );
}
