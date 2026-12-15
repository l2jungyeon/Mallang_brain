import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:mallang_brain/features/screening/data/wav_validator.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/cdt_input.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';

import 'audio_test_support.dart';

class SyntheticHttpInput {
  SyntheticHttpInput(this.input, this.directory, this.files);
  final SessionInput input;
  final Directory directory;
  final List<File> files;
  static int _serial = 0;
  static Future<SyntheticHttpInput> create(
    Uint8List png, {
    List<ScreeningTaskType> tasks = const [
      ScreeningTaskType.clockDrawing,
      ScreeningTaskType.pictureDescription,
      ScreeningTaskType.semanticFluency,
    ],
  }) async {
    final sid = 'synthetic_http_${_serial++}';
    final directory = await Directory.systemTemp.createTemp(
      'mallang_http_synthetic_',
    );
    final files = <File>[];
    final attempts = <TaskAttempt>[];
    for (final (index, task) in tasks.indexed) {
      final audioProtocol = task == ScreeningTaskType.pictureDescription
          ? pictureAudioProtocol
          : fluencyAudioProtocol;
      final attempt = TaskAttempt(
        id: '${sid}_${task.id}',
        type: task,
        protocolId: task == ScreeningTaskType.clockDrawing
            ? 'cdt_1110_v1'
            : audioProtocol.id,
      );
      final start = index * 2000;
      final step = StepInput(
        stepId: '${task.id}_input',
        phase: 'single',
        startedMs: start,
        endedMs: start + 1000,
        status: InputStatus.completed,
      );
      attempt.steps.add(step);
      attempt.status = InputStatus.completed;
      if (task == ScreeningTaskType.clockDrawing) {
        attempt.cdtInput = CdtCapture(
          png: png,
          drawing: CdtDrawingSnapshot(
            attemptId: attempt.id,
            protocol: const CdtProtocol(),
            durationMs: 1000,
            qualityFlags: const ['demo_protocol'],
            strokes: [
              CdtStroke(
                id: 'stroke_1',
                status: CdtStrokeStatus.completed,
                points: [
                  CdtPoint(
                    x: .125,
                    y: .25,
                    elapsedMs: 10,
                    event: CdtPointerEvent.down,
                  ),
                  CdtPoint(
                    x: .875,
                    y: .25,
                    elapsedMs: 20,
                    event: CdtPointerEvent.up,
                  ),
                ],
              ),
            ],
          ),
        );
      } else {
        final bytes = syntheticWav();
        final file = File(
          '${directory.path}${Platform.pathSeparator}${task.id}.wav',
        );
        await file.writeAsBytes(bytes, flush: true);
        files.add(file);
        attempt.audioInput = AudioCapture(
          sessionId: sid,
          attemptId: attempt.id,
          stepId: step.stepId,
          phase: step.phase,
          path: file.path,
          protocol: audioProtocol,
          file: inspectDemoWav(bytes, audioProtocol),
          startedSessionMs: start,
          stoppedSessionMs: start + 1000,
          recorderReported: const AudioFacts(verification: 'not_reported'),
          stopReason: 'manual',
        );
      }
      attempts.add(attempt);
    }
    return SyntheticHttpInput(SessionInput(sid, attempts), directory, files);
  }

  Future<void> dispose() async {
    for (final file in files) {
      if (await file.exists()) await file.delete();
    }
    await directory.delete();
  }
}

typedef HttpReply = Future<ResponseBody> Function(
  RequestOptions options,
  Uint8List bytes,
);

class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.reply);
  final HttpReply reply;
  final List<RequestOptions> requests = [];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final bytes = BytesBuilder();
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.add(chunk);
      }
    }
    return reply(options, bytes.takeBytes());
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonReply(Object? data, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
