import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart' hide AudioContext;
import 'package:dio/dio.dart';
import 'package:record/record.dart';

import '../../../core/api_client.dart';
import '../domain/audio_input.dart';
import '../domain/audio_ports.dart';
import '../presentation/audio_capture_controller.dart';
import 'wav_validator.dart';

/// Web build: the browser microphone (getUserMedia) records through record_web,
/// whose worklet resamples to the requested 16 kHz mono PCM16 WAV. Recordings
/// live only in this tab's memory and are removed when the attempt ends.
/// Browsers allow the microphone only on https or http://localhost.
AudioCaptureController createPlatformAudioController(AudioContext context) {
  final files = MemoryAudioFileStore();
  return AudioCaptureController(
    context: context,
    recorder: WebRecorder(files),
    player: WebAudioPlayer(files),
    files: files,
  );
}

Future<Uint8List> readCapturedAudio(String path) async {
  final bytes = MemoryAudioFileStore._recordings[path];
  if (bytes == null) throw const ApiFailure('INPUT_FILE_UNAVAILABLE');
  return bytes;
}

class WebRecorder implements RecorderPort {
  WebRecorder(this._files);
  final MemoryAudioFileStore _files;
  AudioRecorder? _recorder;
  StreamSubscription<RecordState>? _states;
  final _interruptions = StreamController<void>.broadcast();
  AudioFacts _reported = const AudioFacts(verification: 'not_reported');
  bool _expectedStop = true;
  bool _observedRecording = false;
  String? _path;
  @override
  AudioFacts get reported => _reported;
  @override
  Stream<void> get interruptions => _interruptions.stream;

  AudioRecorder get _native {
    if (_recorder == null) {
      _recorder = AudioRecorder();
      _states = _recorder!.onStateChanged().listen((state) {
        if (state == RecordState.record) _observedRecording = true;
        if (_observedRecording &&
            !_expectedStop &&
            (state == RecordState.pause || state == RecordState.stop)) {
          _interruptions.add(null);
        }
      }, onError: (_) => _interruptions.add(null));
    }
    return _recorder!;
  }

  @override
  Future<MicrophonePermission> permission({required bool request}) async {
    try {
      return await _native.hasPermission(request: request)
          ? MicrophonePermission.granted
          : MicrophonePermission.denied;
    } catch (_) {
      // No mediaDevices: insecure origin (not https/localhost) or no microphone.
      return MicrophonePermission.unsupported;
    }
  }

  @override
  Future<bool> openSettings() async => false;
  @override
  Future<bool> supportsWav() => _native.isEncoderSupported(AudioEncoder.wav);

  @override
  Future<void> start(String path, AudioProtocol protocol) async {
    _expectedStop = false;
    _path = path;
    _reported = const AudioFacts(verification: 'not_reported');
    await _native.setOnConfigChanged((config) {
      _reported = AudioFacts(
        codec: config.encoder == AudioEncoder.wav ? 'pcm_s16le' : null,
        container: config.encoder == AudioEncoder.wav ? 'wav' : null,
        sampleRateHz: config.sampleRate,
        channels: config.numChannels,
        verification: 'recorder_adjusted_config_unverified',
      );
    });
    // autoGain/echoCancel/noiseSuppress stay off (record defaults): the speech
    // model measures pauses, which noise suppression would erase or stretch.
    await _native.start(
      RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: protocol.sampleRateHz,
        numChannels: protocol.channels,
        // Background noise hides pauses from the speech model's VAD (server
        // also denoises when pauses cannot be found). No auto gain: it lifts
        // the noise floor in pauses.
        noiseSuppress: true,
      ),
      path: path,
    );
  }

  /// record_web returns a blob: URL; copy it into memory under our own path.
  @override
  Future<String?> stop() async {
    _expectedStop = true;
    final url = await _native.stop();
    final path = _path;
    if (url == null || path == null) return null;
    final response = await Dio().get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null) return null;
    _files._store(path, Uint8List.fromList(bytes));
    return path;
  }

  @override
  Future<void> cancel() async {
    _expectedStop = true;
    await _recorder?.cancel();
  }

  @override
  Future<void> dispose() async {
    await _states?.cancel();
    await _recorder?.dispose();
    await _interruptions.close();
  }
}

class WebAudioPlayer implements AudioPlayerPort {
  WebAudioPlayer(this._files);
  final MemoryAudioFileStore _files;
  AudioPlayer? _player;
  StreamSubscription<void>? _complete;
  final _completed = StreamController<void>.broadcast();
  @override
  Stream<void> get completed => _completed.stream;
  AudioPlayer get _native {
    if (_player == null) {
      AudioLogger.logLevel = AudioLogLevel.none;
      _player = AudioPlayer();
      _complete = _player!.onPlayerComplete.listen(
        (_) => _completed.add(null),
        onError: (_) => _completed.addError(StateError('Playback failed')),
      );
    }
    return _player!;
  }

  @override
  Future<void> play(String path) {
    final bytes = MemoryAudioFileStore._recordings[path];
    if (bytes == null || !_files._owned.contains(path)) {
      throw StateError('Unknown recording');
    }
    return _native.play(
      UrlSource('data:audio/wav;base64,${base64Encode(bytes)}'),
    );
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    await _complete?.cancel();
    await _player?.dispose();
    await _completed.close();
  }
}

/// In-memory stand-in for the app-private temp directory used on Android.
class MemoryAudioFileStore implements AudioFileStore {
  static final Map<String, Uint8List> _recordings = {};
  static int _serial = 0;
  final Set<String> _owned = {};

  void _store(String path, Uint8List bytes) {
    if (_owned.contains(path)) _recordings[path] = bytes;
  }

  @override
  Future<String> createPath(String attemptId) async {
    final path = 'memory://audio_${_serial++}.wav';
    _owned.add(path);
    return path;
  }

  @override
  Future<VerifiedAudioFile> validate(
    String path,
    AudioProtocol protocol,
  ) async {
    final bytes = _recordings[path];
    if (!_owned.contains(path) || bytes == null) {
      throw const FormatException('Unknown audio reference');
    }
    return inspectDemoWav(bytes, protocol);
  }

  @override
  Future<bool> delete(String path) async {
    if (!_owned.remove(path)) return false;
    _recordings.remove(path);
    return true;
  }
}
