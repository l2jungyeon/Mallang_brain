import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/audio_input.dart';
import '../domain/audio_ports.dart';
import '../domain/screening_plan.dart';

enum AudioStage {
  ready,
  requestingPermission,
  denied,
  permanentlyDenied,
  unsupported,
  starting,
  recording,
  stopping,
  validating,
  captured,
  submitting,
  submitted,
  invalid,
  error,
  interrupted,
}

class AudioContext {
  const AudioContext({
    required this.sessionId,
    required this.attemptId,
    required this.stepId,
    required this.phase,
    required this.protocol,
    required this.clock,
  });
  final String sessionId, attemptId, stepId, phase;
  final AudioProtocol protocol;
  final MonotonicClock clock;
}

typedef AudioControllerFactory = AudioCaptureController Function(
  AudioContext context,
);

class AudioCaptureController extends ChangeNotifier {
  AudioCaptureController({
    required this.context,
    required this.recorder,
    required this.player,
    required this.files,
    this.automaticTicks = true,
  }) {
    _interruptions = recorder.interruptions.listen(
      (_) {
        if (isRecordingOperation) unawaited(close());
      },
      onError: (_) {
        if (isRecordingOperation) unawaited(close());
      },
    );
    _playback = player.completed.listen(
      (_) {
        playing = false;
        _notify();
      },
      onError: (_) {
        playing = false;
        playbackFailed = true;
        _notify();
      },
    );
  }
  final AudioContext context;
  final RecorderPort recorder;
  final AudioPlayerPort player;
  final AudioFileStore files;
  final bool automaticTicks;
  AudioStage stage = AudioStage.ready;
  AudioCapture? capture;
  String? _path;
  int? _startedMs;
  bool playing = false, playbackFailed = false, cleanupFailed = false;
  bool _closed = false,
      _disposed = false,
      _started = false,
      _transferred = false;
  bool _playBusy = false;
  Future<void> _pending = Future.value();
  Future<void>? _closing;
  Timer? _timer;
  late final StreamSubscription<void> _interruptions, _playback;
  bool get requestingPermission => stage == AudioStage.requestingPermission;
  bool get isRecordingOperation => [
    AudioStage.starting,
    AudioStage.recording,
    AudioStage.stopping,
    AudioStage.validating,
  ].contains(stage);
  bool get canStart =>
      !_closed && [AudioStage.ready, AudioStage.denied].contains(stage);
  bool get canSubmit =>
      !_closed && stage == AudioStage.captured && capture != null && !_playBusy;
  bool get canRestart =>
      !_closed &&
      !requestingPermission &&
      !isRecordingOperation &&
      stage != AudioStage.submitting &&
      stage != AudioStage.submitted;
  int get elapsedMs => _startedMs == null
      ? 0
      : (context.clock.elapsedMs - _startedMs!).clamp(
          0,
          context.protocol.maximumMs,
        );
  int get remainingMs => context.protocol.maximumMs - elapsedMs;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _queue(Future<void> Function() action) {
    final operation = _pending.then((_) => action());
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> start() {
    if (!canStart) return Future.value();
    stage = AudioStage.requestingPermission;
    _notify();
    return _queue(() async {
      try {
        final permission = await recorder.permission(request: true);
        if (_closed) return;
        stage = switch (permission) {
          MicrophonePermission.granted => AudioStage.starting,
          MicrophonePermission.denied => AudioStage.denied,
          MicrophonePermission.permanentlyDenied =>
            AudioStage.permanentlyDenied,
          MicrophonePermission.unsupported => AudioStage.unsupported,
        };
        _notify();
        if (permission != MicrophonePermission.granted) return;
        if (!await recorder.supportsWav()) {
          if (!_closed) stage = AudioStage.unsupported;
          return;
        }
        if (_closed) return;
        _path = await files.createPath(context.attemptId);
        if (_closed) return;
        await recorder.start(_path!, context.protocol);
        _started = true;
        if (_closed) return;
        _startedMs = context.clock.elapsedMs;
        stage = AudioStage.recording;
        if (automaticTicks) {
          _timer = Timer.periodic(
            const Duration(milliseconds: 100),
            (_) => tick(),
          );
        }
      } catch (_) {
        if (!_closed) stage = AudioStage.error;
        try {
          await recorder.cancel();
        } catch (_) {
          cleanupFailed = true;
        }
        _started = false;
        await _deleteOwned();
      } finally {
        _notify();
      }
    });
  }

  void tick() {
    if (_closed || stage != AudioStage.recording) return;
    if (remainingMs <= 0) {
      unawaited(
        stop(
          reason: context.protocol.taskType == 'semantic_fluency'
              ? 'time_limit'
              : 'maximum',
        ),
      );
    } else {
      _notify();
    }
  }

  Future<void> stop({String reason = 'manual'}) {
    if (_closed || stage != AudioStage.recording) return Future.value();
    stage = AudioStage.stopping;
    _timer?.cancel();
    final endedMs = context.clock.elapsedMs;
    _notify();
    return _queue(() async {
      try {
        _started = false; // A concurrent close must not issue a second stop.
        final stoppedPath = await recorder.stop();
        if (_closed) return;
        if (stoppedPath == null ||
            stoppedPath != _path ||
            _startedMs == null ||
            endedMs <= _startedMs!) {
          throw const FormatException('Invalid recording');
        }
        stage = AudioStage.validating;
        _notify();
        final file = await files.validate(_path!, context.protocol);
        if (_closed) return;
        capture = AudioCapture(
          sessionId: context.sessionId,
          attemptId: context.attemptId,
          stepId: context.stepId,
          phase: context.phase,
          path: _path!,
          protocol: context.protocol,
          file: file,
          startedSessionMs: _startedMs!,
          stoppedSessionMs: endedMs,
          recorderReported: recorder.reported,
          stopReason: reason,
        );
        stage = AudioStage.captured;
      } on FormatException {
        if (!_closed) stage = AudioStage.invalid;
        await _deleteOwned();
      } catch (_) {
        if (!_closed) stage = AudioStage.error;
        // stop failure may leave native recording active.
        try {
          await recorder.cancel();
        } catch (_) {}
        await _deleteOwned();
      } finally {
        _notify();
      }
    });
  }

  Future<void> togglePlayback() {
    if (!canSubmit || _playBusy) return Future.value();
    _playBusy = true;
    final stopPlayback = playing;
    return _queue(() async {
      try {
        if (_closed) return;
        if (stopPlayback) {
          await player.stop();
          playing = false;
        } else {
          playbackFailed = false;
          await player.play(capture!.path);
          if (!_closed) playing = true;
        }
      } catch (_) {
        playing = false;
        playbackFailed = true;
      } finally {
        _playBusy = false;
        _notify();
      }
    });
  }

  Future<void> stopPlayback() => _queue(() async {
    try {
      await player.stop();
    } catch (_) {
      playbackFailed = true;
    }
    playing = false;
    _notify();
  });
  Future<void> openPermissionSettings() async {
    if (_closed || stage != AudioStage.permanentlyDenied) return;
    try {
      await recorder.openSettings();
    } catch (_) {
      if (!_closed) stage = AudioStage.error;
    }
    _notify();
  }

  Future<void> refreshPermission() async {
    if (_closed || stage != AudioStage.permanentlyDenied) return;
    try {
      if (await recorder.permission(request: false) ==
              MicrophonePermission.granted &&
          !_closed) {
        stage = AudioStage.ready;
      }
    } catch (_) {}
    _notify();
  }

  /// Returns the file only after preview is stopped. Caller takes ownership.
  Future<AudioCapture?> prepareSubmission() async {
    if (!canSubmit) return null;
    stage = AudioStage.submitting;
    _notify();
    await stopPlayback();
    if (_closed) return null;
    try {
      await files.validate(capture!.path, context.protocol);
    } catch (_) {
      if (!_closed) stage = AudioStage.invalid;
      await _deleteOwned();
      _notify();
      return null;
    }
    if (_closed) return null;
    return capture;
  }

  void transferToSession() {
    if (_closed || stage != AudioStage.submitting) {
      throw StateError('No submission');
    }
    _transferred = true;
    stage = AudioStage.submitted;
    _notify();
  }

  Future<void> _cancelRecorder() async {
    if (!_started) return;
    _started = false;
    try {
      await recorder.cancel();
    } catch (_) {
      cleanupFailed = true;
    }
  }

  Future<void> _deleteOwned() async {
    if (_path == null || _transferred) return;
    try {
      if (!await files.delete(_path!)) {
        cleanupFailed = true;
      } else {
        _path = null;
      }
    } catch (_) {
      cleanupFailed = true;
    }
  }

  Future<void> close() {
    if (_closing != null) return _closing!;
    final completion = Completer<void>();
    _closing = completion.future;
    _closed = true;
    _timer?.cancel();
    if (!_transferred) stage = AudioStage.interrupted;
    _notify();
    _queue(() async {
      await _cancelRecorder();
      try {
        await player.stop();
      } catch (_) {
        cleanupFailed = true;
      }
      playing = false;
      await _deleteOwned();
      await _interruptions.cancel();
      await _playback.cancel();
      try {
        await recorder.dispose();
      } catch (_) {
        cleanupFailed = true;
      }
      try {
        await player.dispose();
      } catch (_) {
        cleanupFailed = true;
      }
      _notify();
    }).then(
      (_) => completion.complete(),
      onError: (Object error, StackTrace stack) =>
          completion.completeError(error, stack),
    );
    return _closing!;
  }

  @override
  void dispose() {
    if (_disposed) return;
    unawaited(close());
    _disposed = true;
    super.dispose();
  }
}
