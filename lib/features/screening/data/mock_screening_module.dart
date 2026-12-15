import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/models.dart';
import '../domain/screening_module.dart';

enum MockScenario { completed, partial, error }

class MockScreeningModule implements ScreeningModule {
  MockScreeningModule({
    this.scenario = MockScenario.completed,
    this.delay = const Duration(milliseconds: 700),
    AssetBundle? bundle,
  }) : bundle = bundle ?? rootBundle;
  final MockScenario scenario;
  final Duration delay;
  final AssetBundle bundle;
  final Map<String, SessionInput> _jobs = {};
  final Set<String> _failedOnce = {};
  @override
  Future<String> submit(SessionInput input) async {
    if (input.attempts.isEmpty ||
        input.attempts.any(
          (a) =>
              a.status != InputStatus.completed ||
              (a.type == ScreeningTaskType.trailMakingB &&
                  a.tmtBInput == null) ||
              (a.type == ScreeningTaskType.delayedRecall &&
                  a.recallInput == null),
        )) {
      throw StateError('Unsupported or incomplete Mock input');
    }
    for (final attempt in input.attempts) {
      if (attempt.type == ScreeningTaskType.pictureDescription ||
          attempt.type == ScreeningTaskType.semanticFluency) {
        final audio = attempt.audioInput;
        if (audio == null ||
            audio.sessionId != input.sessionId ||
            audio.attemptId != attempt.id ||
            audio.protocol.id != attempt.protocolId ||
            audio.protocol.taskType != attempt.type.id ||
            audio.file.byteLength <= 44 ||
            !attempt.steps.any(
              (s) =>
                  s.stepId == audio.stepId &&
                  s.phase == audio.phase &&
                  s.status == InputStatus.completed,
            )) {
          throw StateError('Audio input mismatch');
        }
      }
    }
    final id = 'mock_${input.sessionId}';
    _jobs.putIfAbsent(id, () => input);
    return id;
  }

  @override
  Future<ScreeningResult> getStatus(String analysisId) async {
    await Future<void>.delayed(delay);
    final input = _jobs[analysisId];
    if (input == null) throw StateError('Cancelled or unknown job');
    if (scenario == MockScenario.error && _failedOnce.add(analysisId)) {
      final error = jsonDecode(
        await bundle.loadString('assets/mock/screening_error.json'),
      ) as Map<String, dynamic>;
      throw StateError((error['error'] as Map)['code'] as String);
    }
    final name = scenario == MockScenario.partial ? 'partial' : 'completed';
    final json = jsonDecode(
      await bundle.loadString('assets/mock/screening_$name.json'),
    ) as Map<String, dynamic>;
    json['session_id'] = input.sessionId;
    json['analysis_id'] = analysisId;
    json['protocol_id'] = input.protocolId;
    json['expected_task_types'] = input.attempts.map((a) => a.type.id).toList();
    final rows = json['task_results'] as List;
    rows.removeWhere(
      (item) => !input.attempts.any((a) => a.type.id == item['task_type']),
    );
    rows.sort(
      (a, b) => input.attempts
          .indexWhere((t) => t.type.id == a['task_type'])
          .compareTo(
            input.attempts.indexWhere((t) => t.type.id == b['task_type']),
          ),
    );
    for (final item in json['task_results'] as List) {
      final type = ScreeningTaskType.parse(item['task_type']);
      item['attempt_id'] = input.attempts.firstWhere((a) => a.type == type).id;
    }
    return ScreeningResult.fromJson(json);
  }

  @override
  Future<void> cancel(String analysisId) async {
    _jobs.remove(analysisId);
    _failedOnce.remove(analysisId);
  }
}
