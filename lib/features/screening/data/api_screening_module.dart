import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/api_client.dart';
import '../domain/audio_input.dart';
import '../domain/models.dart';
import '../domain/screening_module.dart';
import 'platform_audio.dart' show readCapturedAudio;

/// Upper bound for one result read while real models run on the server.
const analysisReceiveTimeout = Duration(seconds: 90);

class ApiScreeningModule
    implements
        ScreeningModule,
        SessionRequestLifecycle,
        GuidelineRetryModule,
        PictureStimulusSource {
  ApiScreeningModule(
    this.client, {
    required this.uploadAllowed,
    this.scenario = 'completed',
  });
  final ApiClient client;
  final bool uploadAllowed;
  final String scenario;
  final Map<String, _Submission> _sessions = {};
  final Map<String, _Submission> _jobs = {};
  bool _guidelineEnabled = false;
  @override
  bool get supportsGuidelineRetry => _guidelineEnabled;
  @override
  Future<void> retryGuideline(String analysisId) async {
    final s = _jobs[analysisId];
    if (s == null || s.released) throw const ApiFailure('CANCELLED');
    final key = s.key('guideline_retry_${++s.guidelineRetries}');
    await client.create(
      'analyses/$analysisId/guideline/retry',
      key,
      () => <String, Object?>{},
      s.token,
    );
  }

  @override
  Future<PictureStimulus?> loadPictureStimulus() async {
    try {
      final response = await client.dio.get<List<int>>(
        'stimuli/$cookieTheftStimulusId',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (response.statusCode != 200 ||
          bytes == null ||
          bytes.length < 8 ||
          bytes.length > 5 * 1024 * 1024) {
        return null;
      }
      final png = bytes[0] == 0x89 && bytes[1] == 0x50;
      final jpeg = bytes[0] == 0xff && bytes[1] == 0xd8;
      if (!png && !jpeg) return null;
      return PictureStimulus(
        cookieTheftStimulusId,
        Uint8List.fromList(bytes),
        cookieTheftCredit,
      );
    } catch (_) {
      return null; // Not provided on this server: keep the built-in scene.
    }
  }

  @override
  Future<String> submit(SessionInput input) {
    if (!uploadAllowed) {
      return Future.error(const ApiFailure('UPLOAD_CONSENT_REQUIRED'));
    }
    final submission = _sessions.putIfAbsent(
      input.sessionId,
      () => _Submission(input),
    );
    if (submission.metadata != jsonEncode(input.toMetadataJson())) {
      return Future.error(const ApiFailure('SESSION_INPUT_CHANGED'));
    }
    if (submission.released) return Future.error(const ApiFailure('CANCELLED'));
    if (submission.work != null) return submission.work!;
    final work = _submit(submission);
    submission.work = work;
    // Keep receipt/keys/snapshots for retry, but let a failed submission run again.
    unawaited(
      work.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(submission.work, work)) submission.work = null;
        },
      ),
    );
    return work;
  }

  Future<String> _submit(_Submission s) async {
    try {
      s.checkActive();
      // Copy files under the controller's session lease before any network I/O.
      if (s.uploads == null) {
        final uploads = <_Upload>[];
        for (final attempt in s.input.attempts) {
          if (attempt.status != InputStatus.completed) {
            throw const ApiFailure('INCOMPLETE_INPUT');
          }
          final metadata = <String, Object?>{
            'client_session_id': s.input.sessionId,
            'plan_id': s.input.protocolId,
            ...attempt.toMetadataJson(),
            if (attempt.type == ScreeningTaskType.delayedRecall &&
                attempt.recallDetail != null)
              'recall_detail': attempt.recallDetail!.toJson(),
          };
          final parts = <String, Uint8List>{};
          if (attempt.type == ScreeningTaskType.clockDrawing) {
            final capture = attempt.cdtInput;
            if (capture == null) throw const ApiFailure('MISSING_INPUT');
            parts['image'] = capture.png;
            parts['strokes'] = Uint8List.fromList(
              utf8.encode(capture.strokesJson),
            );
          } else if (attempt.type == ScreeningTaskType.pictureDescription ||
              attempt.type == ScreeningTaskType.semanticFluency) {
            final capture = attempt.audioInput;
            if (capture == null ||
                capture.attemptId != attempt.id ||
                capture.sessionId != s.input.sessionId) {
              throw const ApiFailure('INPUT_IDENTITY_MISMATCH');
            }
            parts['audio'] = await readCapturedAudio(capture.path);
            if (parts['audio']!.length != capture.file.byteLength) {
              throw const ApiFailure('INPUT_FILE_CHANGED');
            }
          } else if (attempt.type == ScreeningTaskType.trailMakingB
              ? attempt.tmtBInput == null
              : attempt.recallInput == null) {
            throw const ApiFailure('MISSING_INPUT');
          }
          s.checkActive();
          uploads.add(_Upload(attempt, jsonEncode(metadata), parts));
        }
        s.uploads = uploads;
        // Keep a single upload copy for retry until the server acknowledges it.
        for (final upload in uploads) {
          upload.attempt.recallDetail = null;
        }
      }
      final health = await client.get('health', token: s.token);
      if (health is! Map ||
          health['status'] != 'ok' ||
          !supportedAnalysisModes.contains(health['analysis_mode'])) {
        throw const ApiFailure('UNSUPPORTED_SERVER');
      }
      _guidelineEnabled = health['guideline_mode'] == 'bedrock';
      if (s.serverId == null) {
        final response = await client.create(
          'sessions',
          s.key('session'),
          () => {
            'schema_version': s.input.schemaVersion,
            'client_session_id': s.input.sessionId,
            'plan_id': s.input.protocolId,
            'expected_task_types': s.input.attempts
                .map((a) => a.type.id)
                .toList(),
            'locale': 'ko-KR',
            'scenario': scenario,
            'consent': {
              'upload_allowed': true,
              'consent_version': 'demo_upload_v1',
            },
          },
          s.token,
        );
        s.serverId = _id(response, 'session_id');
        if ((response as Map)['client_session_id'] != s.input.sessionId) {
          throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
        }
      }
      for (final upload in s.uploads!) {
        final attempt = upload.attempt;
        if (!s.attemptIds.containsKey(attempt.id)) {
          final response = await client.create(
            'sessions/${s.serverId}/attempts',
            s.key('attempt_${attempt.id}'),
            () => {
              'client_attempt_id': attempt.id,
              'task_type': attempt.type.id,
              'protocol_id': attempt.protocolId,
              'input_status': 'completed',
              'steps': attempt.steps.map((e) => e.toJson()).toList(),
            },
            s.token,
          );
          if ((response as Map)['client_attempt_id'] != attempt.id ||
              response['session_id'] != s.serverId) {
            throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
          }
          s.attemptIds[attempt.id] = _id(response, 'attempt_id');
        }
        if (!s.assetIds.containsKey(attempt.id)) {
          final aid = s.attemptIds[attempt.id]!;
          final response = await client.create(
            'sessions/${s.serverId}/attempts/$aid/assets',
            s.key('asset_${attempt.id}'),
            upload.form,
            s.token,
          );
          if ((response as Map)['session_id'] != s.serverId ||
              response['attempt_id'] != aid) {
            throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
          }
          s.assetIds[attempt.id] = _id(response, 'asset_id');
          upload.metadata = null;
        }
      }
      if (s.analysisId == null) {
        final response = await client.create(
          'sessions/${s.serverId}/analyze',
          s.key('analysis'),
          () => {
            'schema_version': '1.0',
            'analysis_mode': 'mock',
            'attempts': s.input.attempts
                .map(
                  (a) => {
                    'attempt_id': s.attemptIds[a.id],
                    'task_type': a.type.id,
                    'input_status': 'completed',
                    'asset_id': s.assetIds[a.id],
                  },
                )
                .toList(),
          },
          s.token,
        );
        if ((response as Map)['session_id'] != s.serverId) {
          throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
        }
        s.analysisId = _id(response, 'analysis_id');
      }
      s.checkActive();
      _jobs[s.analysisId!] = s;
      return s.analysisId!;
    } on FileSystemException {
      throw const ApiFailure('INPUT_FILE_UNAVAILABLE');
    } on DioException {
      throw const ApiFailure('CANCELLED');
    } on TypeError {
      throw const ApiFailure('INVALID_RESPONSE');
    }
  }

  static String _id(dynamic response, String key) {
    final value = response is Map ? response[key] : null;
    if (value is! String ||
        !RegExp(r'^[a-zA-Z0-9_.:-]{1,160}$').hasMatch(value)) {
      throw const ApiFailure('INVALID_RESPONSE');
    }
    return value;
  }

  @override
  Future<ScreeningResult> getStatus(String analysisId) async {
    final s = _jobs[analysisId];
    if (s == null || s.released) throw const ApiFailure('CANCELLED');
    // The server runs the real analyzers inside this request (CDT on CPU,
    // speech features), so it may take far longer than a plain read.
    final json = await client.get(
      'analyses/$analysisId',
      token: s.token,
      receiveTimeout: analysisReceiveTimeout,
    );
    if (s.released) throw const ApiFailure('CANCELLED');
    try {
      final body = Map<String, dynamic>.from(json as Map);
      if (body['session_id'] != s.serverId ||
          body['analysis_id'] != analysisId ||
          body['protocol_id'] != s.input.protocolId) {
        throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
      }
      for (final row in body['task_results'] as List) {
        final attempt = s.input.attempts
            .where((a) => a.type.id == row['task_type'])
            .single;
        if (row['attempt_id'] != s.attemptIds[attempt.id] ||
            row['client_attempt_id'] != attempt.id) {
          throw const ApiFailure('RESPONSE_IDENTITY_MISMATCH');
        }
      }
      return ScreeningResult.fromJson(
        body,
        expectedTasks: s.input.attempts.map((a) => a.type),
      );
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure('INVALID_RESPONSE');
    }
  }

  @override
  Future<void> cancel(String analysisId) async {
    await client.post('analyses/$analysisId/cancel');
  }

  @override
  Future<void> releaseSession(String clientSessionId) async {
    final s = _sessions[clientSessionId];
    if (s == null) return;
    s.released = true;
    s.token.cancel();
    try {
      await s.work;
    } catch (_) {
      /* settle before deleting leased files */
    }
    if (s.serverId != null) {
      try {
        await client.delete('sessions/${s.serverId}');
      } catch (_) {
        /* server TTL */
      }
    }
    s.uploads = null;
    _jobs.remove(s.analysisId);
    _sessions.remove(clientSessionId);
  }
}

class _Submission {
  int guidelineRetries = 0;
  _Submission(this.input) : metadata = jsonEncode(input.toMetadataJson());
  final SessionInput input;
  final String metadata;
  final CancelToken token = CancelToken();
  final Map<String, String> attemptIds = {}, assetIds = {};
  List<_Upload>? uploads;
  String? serverId, analysisId;
  Future<String>? work;
  bool released = false;
  void checkActive() {
    if (released || token.isCancelled) throw const ApiFailure('CANCELLED');
  }

  String key(String operation) => '${input.sessionId}:$operation';
}

class _Upload {
  _Upload(this.attempt, this.metadata, this.parts);
  final TaskAttempt attempt;
  String? metadata;
  final Map<String, Uint8List> parts;
  FormData form() => FormData.fromMap({
    'metadata': metadata!,
    for (final entry in parts.entries)
      entry.key: MultipartFile.fromBytes(
        entry.value,
        filename: entry.key == 'image'
            ? 'input.png'
            : entry.key == 'strokes'
            ? 'strokes.json'
            : 'input.wav',
        contentType: DioMediaType.parse(
          entry.key == 'image'
              ? 'image/png'
              : entry.key == 'strokes'
              ? 'application/json'
              : 'audio/wav',
        ),
      ),
  });
}
