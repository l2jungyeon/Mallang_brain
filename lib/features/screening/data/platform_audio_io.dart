import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart' hide AudioContext;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../domain/audio_input.dart';
import '../domain/audio_ports.dart';
import '../presentation/audio_capture_controller.dart';
import 'wav_validator.dart';

/// Bytes of a captured recording for upload (app-private temp file on Android).
Future<Uint8List> readCapturedAudio(String path) => File(path).readAsBytes();

AudioCaptureController createPlatformAudioController(AudioContext context) =>
    AudioCaptureController(
      context: context,
      recorder: PlatformRecorder(),
      player: PlatformAudioPlayer(),
      files: LocalAudioFileStore(),
    );

class PlatformRecorder implements RecorderPort {
  AudioRecorder? _recorder;
  StreamSubscription<RecordState>? _states;
  final _interruptions = StreamController<void>.broadcast();
  AudioFacts _reported = const AudioFacts(verification: 'not_reported');
  bool _expectedStop = true;
  bool _observedRecording = false;
  @override
  AudioFacts get reported => _reported;
  @override
  Stream<void> get interruptions => _interruptions.stream;
  @override
  Future<MicrophonePermission> permission({required bool request}) async {
    // iOS: permission_handler compiles the microphone check in only when
    // ios/Runner/Info.plist has NSMicrophoneUsageDescription.
    if (!Platform.isAndroid && !Platform.isIOS) {
      return MicrophonePermission.unsupported;
    }
    var status = await Permission.microphone.status;
    if (request && !status.isGranted && !status.isPermanentlyDenied) {
      status = await Permission.microphone.request();
    }
    if (status.isGranted) return MicrophonePermission.granted;
    if (status.isPermanentlyDenied) {
      return MicrophonePermission.permanentlyDenied;
    }
    if (status.isRestricted || status.isLimited) {
      return MicrophonePermission.unsupported;
    }
    return MicrophonePermission.denied;
  }

  @override
  Future<bool> openSettings() => openAppSettings();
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
  Future<bool> supportsWav() => _native.isEncoderSupported(AudioEncoder.wav);
  @override
  Future<void> start(String path, AudioProtocol protocol) async {
    _expectedStop = false;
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

  @override
  Future<String?> stop() {
    _expectedStop = true;
    return _native.stop();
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

class PlatformAudioPlayer implements AudioPlayerPort {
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
  Future<void> play(String path) => _native.play(DeviceFileSource(path));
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

/// Owns only generated files in a dedicated directory under app-private cache.
class LocalAudioFileStore implements AudioFileStore {
  static Future<Directory>? _runDirectory;
  static int _serial = 0;
  final Set<String> _owned = {};
  static Future<Directory> _initialize() async {
    final temp = await getTemporaryDirectory();
    final root = Directory(
      '${temp.path}${Platform.pathSeparator}mallang_audio_v1',
    );
    await root.create(recursive: true);
    // Only our old run directories. Never follow links or inspect other cache files.
    await for (final item in root.list(followLinks: false)) {
      if (item is Directory &&
          item.path.split(Platform.pathSeparator).last.startsWith('run_')) {
        try {
          await item.delete(recursive: true);
        } catch (_) {
          /* OS cache eviction remains a fallback. */
        }
      }
    }
    return Directory(
      '${root.path}${Platform.pathSeparator}run_${DateTime.now().microsecondsSinceEpoch}',
    ).create();
  }

  @override
  Future<String> createPath(String attemptId) async {
    final run = await (_runDirectory ??= _initialize());
    final path = '${run.path}${Platform.pathSeparator}audio_${_serial++}.wav';
    _owned.add(path);
    return path;
  }

  @override
  Future<VerifiedAudioFile> validate(
    String path,
    AudioProtocol protocol,
  ) async {
    if (!_owned.contains(path)) {
      throw const FormatException('Unknown audio reference');
    }
    final file = File(path);
    if (!await file.exists() || await file.length() > 10 * 1024 * 1024) {
      throw const FormatException('Invalid audio file');
    }
    return inspectDemoWav(await file.readAsBytes(), protocol);
  }

  @override
  Future<bool> delete(String path) async {
    if (!_owned.contains(path)) return false;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
      _owned.remove(path);
      return true;
    } catch (_) {
      return false;
    }
  }
}
