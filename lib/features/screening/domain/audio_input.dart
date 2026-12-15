import 'dart:typed_data';

/// Local collection protocols, not clinical timing or server acceptance rules.
class AudioProtocol {
  const AudioProtocol({
    required this.id,
    required this.taskType,
    required this.maximumMs,
    this.stimulusId,
    this.categoryId,
    this.categoryLabel,
    this.sampleRateHz = 16000,
    this.channels = 1,
    this.fixedDuration = false,
    this.stimulusImage,
    this.stimulusCredit,
  });
  final String id;
  final String taskType;
  final int maximumMs;
  final String? stimulusId;
  final String? categoryId;
  final String? categoryLabel;
  final int sampleRateHz;
  final int channels;

  /// True: the model expects exactly [maximumMs]; an early manual stop is
  /// allowed but the server scores it as insufficient_data.
  final bool fixedDuration;

  /// Server-provided picture (kept outside the repo/APK). Null: built-in scene.
  final Uint8List? stimulusImage;
  final String? stimulusCredit;

  AudioProtocol withPictureStimulus(PictureStimulus stimulus) => AudioProtocol(
    id: id,
    taskType: taskType,
    maximumMs: maximumMs,
    stimulusId: stimulus.id,
    categoryId: categoryId,
    categoryLabel: categoryLabel,
    sampleRateHz: sampleRateHz,
    channels: channels,
    fixedDuration: fixedDuration,
    stimulusImage: stimulus.image,
    stimulusCredit: stimulus.credit,
  );
  AudioFacts get requested => AudioFacts(
    codec: 'pcm_s16le',
    container: 'wav',
    sampleRateHz: sampleRateHz,
    channels: channels,
    verification: 'requested',
  );
}

/// Picture used by the speech model's training data (PROCESS-2 CTD). The image
/// is copyrighted (PRO-ED), so it is never bundled: the server serves it from a
/// folder outside the repository for the capstone demo only.
class PictureStimulus {
  const PictureStimulus(this.id, this.image, this.credit);
  final String id;
  final Uint8List image;
  final String credit;
}

const cookieTheftStimulusId = 'cookie_theft_bdae_v1';
const cookieTheftCredit =
    'Cookie Theft · Boston Diagnostic Aphasia Examination (Goodglass, Kaplan & Barresi) © PRO-ED, Inc. · 캡스톤 수업 시연용 · 재배포 금지';

const pictureAudioProtocol = AudioProtocol(
  id: 'demo_picture_audio_v1',
  taskType: 'picture_description',
  maximumMs: 120000,
  stimulusId: 'own_park_scene_v1',
);
const fluencyAudioProtocol = AudioProtocol(
  id: 'demo_fluency_audio_v1',
  taskType: 'semantic_fluency',
  // Speech model (p2_voice) was trained on 60 s fluency recordings. 60 s is
  // the limit, but demos may stop early: the server scores >= 15 s and flags
  // fluency_shorter_than_60s.
  maximumMs: 60000,
  categoryId: 'demo_animals_v1',
  categoryLabel: '동물',
);

class AudioFacts {
  const AudioFacts({
    this.codec,
    this.container,
    this.sampleRateHz,
    this.channels,
    this.durationMs,
    required this.verification,
  });
  final String? codec;
  final String? container;
  final int? sampleRateHz;
  final int? channels;
  final int? durationMs;
  final String verification;
  Map<String, Object?> toJson() => {
    'codec': codec,
    'container': container,
    'sample_rate_hz': sampleRateHz,
    'channels': channels,
    'duration_ms': durationMs,
    'verification': verification,
  };
}

class VerifiedAudioFile {
  const VerifiedAudioFile(this.byteLength, this.facts);
  final int byteLength;
  final AudioFacts facts;
}

class AudioCapture {
  const AudioCapture({
    required this.sessionId,
    required this.attemptId,
    required this.stepId,
    required this.phase,
    required this.path,
    required this.protocol,
    required this.file,
    required this.startedSessionMs,
    required this.stoppedSessionMs,
    required this.recorderReported,
    required this.stopReason,
  });
  final String sessionId;
  final String attemptId;
  final String stepId;
  final String phase;

  /// App-private temporary reference, deliberately excluded from serialization.
  final String path;
  final AudioProtocol protocol;
  final VerifiedAudioFile file;
  final int startedSessionMs;
  final int stoppedSessionMs;
  final AudioFacts recorderReported;
  final String stopReason;
  Map<String, Object?> toJson() => {
    'session_id': sessionId,
    'attempt_id': attemptId,
    'task_type': protocol.taskType,
    'step_id': stepId,
    'phase': phase,
    'protocol_id': protocol.id,
    'protocol_version': '1',
    'demo_maximum_recording_ms': protocol.maximumMs,
    'locale': 'ko-KR',
    'stimulus_id': protocol.stimulusId,
    'stimulus_version': protocol.stimulusId == null ? null : '1',
    'category_id': protocol.categoryId,
    'requested': protocol.requested.toJson(),
    'recorder_reported': recorderReported.toJson(),
    'file_verified': file.facts.toJson(),
    'byte_length': file.byteLength,
    'started_session_elapsed_ms': startedSessionMs,
    'stopped_session_elapsed_ms': stoppedSessionMs,
    'capture_elapsed_ms': stoppedSessionMs - startedSessionMs,
    'timestamp_origin': 'session_start_monotonic_ms',
    'recording_timestamp_origin': 'successful_recording_start',
    'duration_source': 'wav_header_frames',
    'stop_reason': stopReason,
    'quality_flags': [
      'demo_protocol',
      'mock_analysis',
      if (stopReason == 'maximum') 'development_resource_limit',
    ],
  };
}
