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
