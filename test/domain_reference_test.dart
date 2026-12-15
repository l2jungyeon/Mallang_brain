import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/copy.dart';
import 'package:mallang_brain/features/programs/program_journey.dart';
import 'package:mallang_brain/features/screening/domain/models.dart';

import 'program_journey_test.dart' show catalogue;

Map<String, dynamic> _fixture() =>
    jsonDecode(File('assets/mock/screening_completed.json').readAsStringSync())
        as Map<String, dynamic>;

DomainResult _domain(ScreeningResult r, String id) =>
    r.domains.firstWhere((d) => d.id == id);

/// Same shape the server sends when a real CDT row backs visuospatial.
Map<String, dynamic> _modelCdtResult() {
  final json = _fixture()
    ..['analysis_mode'] = 'mixed'
    ..['recommendations'] = <dynamic>[];
  final cdt = (json['task_results'] as List).firstWhere(
    (r) => r['task_type'] == 'clock_drawing',
  );
  cdt
    ..['analysis_mode'] = 'model'
    ..['raw_score'] = 4
    ..['max_score'] = 5;
  for (final d in json['domains'] as List) {
    if ((d['supporting_tasks'] as List).contains('clock_drawing')) {
      d
        ..['level'] = 'reference_only'
        ..['mapping_version'] = 'model_reference_v1';
    }
  }
  return json;
}

void main() {
  test('model-backed domain is labelled as reference, not a demo', () {
    final result = ScreeningResult.fromJson(_modelCdtResult());
    final visuospatial = _domain(result, 'visuospatial');
    expect(visuospatial.status, DomainStatus.evaluated);
    expect(domainStatusText(visuospatial), '참고 결과 · 활동 추천에는 반영하지 않아요');
    expect(domainStatusText(_domain(result, 'language')), '데모 예시');
  });

  test('reference-only domains do not reorder the activity plan', () {
    List<String> ids(Map<String, dynamic> json) => ProgramJourneyPlan.compose(
      catalogue(),
      ScreeningResult.fromJson(json),
    ).items.map((i) => i.id).toList();
    final neutral = _fixture()..['recommendations'] = <dynamic>[];
    for (final d in neutral['domains'] as List) {
      d['level'] = 'demo_example';
    }
    expect(ids(_modelCdtResult()), ids(neutral));
  });

  test('a finished Q5 result keeps Q5-only domains evaluated', () {
    Map<String, dynamic> withQ5(Map<String, dynamic>? q5) {
      final json = _fixture()..['q5_result'] = q5;
      json['expected_task_types'] = [
        ...json['expected_task_types'] as List,
        'trail_making_b',
        'delayed_recall',
      ];
      final episodic = (json['domains'] as List).firstWhere(
        (d) => d['domain_id'] == 'episodic_memory',
      );
      episodic
        ..['status'] = 'evaluated'
        ..['level'] = 'reference_only'
        ..['supporting_tasks'] = ['delayed_recall'];
      return json;
    }

    final ok = ScreeningResult.fromJson(
      withQ5({'status': 'ok', 'positive': false}),
    );
    expect(_domain(ok, 'episodic_memory').status, DomainStatus.evaluated);
    expect(_domain(ok, 'episodic_memory').level, 'reference_only');
    // Without a Q5 result the same domain has no evidence.
    final missing = ScreeningResult.fromJson(
      withQ5({'status': 'not_evaluated', 'reason': 'disabled'}),
    );
    expect(
      _domain(missing, 'episodic_memory').status,
      isNot(DomainStatus.evaluated),
    );
  });

  /// Server output of screening_rules_v1 (backend/app/domain_rules.py).
  Map<String, dynamic> ruleResult(Map<String, String> levels) {
    final json = _fixture()
      ..['recommendations'] = <dynamic>[]
      ..['expected_task_types'] = [
        'clock_drawing',
        'picture_description',
        'semantic_fluency',
        'trail_making_b',
        'delayed_recall',
      ];
    const supports = {
      'visuospatial': ['clock_drawing'],
      'executive_function': ['clock_drawing', 'trail_making_b'],
      'episodic_memory': ['delayed_recall'],
      'processing_speed': ['trail_making_b'],
    };
    for (final d in json['domains'] as List) {
      final level = levels[d['domain_id']];
      if (level == null) {
        d['level'] = 'demo_example';
        continue;
      }
      d
        ..['status'] = 'evaluated'
        ..['level'] = level
        ..['supporting_tasks'] = supports[d['domain_id']]
        ..['mapping_version'] = domainRuleVersion
        ..['limitations'] = ['선별 참고용 기준이며 진단이 아닙니다.'];
    }
    return json;
  }

  test('rule levels are labelled and keep measured-only domains', () {
    final result = ScreeningResult.fromJson(
      ruleResult({
        'visuospatial': practiceLevel,
        'episodic_memory': followUpLevel,
        'processing_speed': noSignalLevel,
      }),
    );
    // Recall and TMT-B rows carry no score of their own; the rule still holds.
    expect(_domain(result, 'episodic_memory').status, DomainStatus.evaluated);
    expect(
      domainStatusText(_domain(result, 'episodic_memory')),
      '추가 확인 권장 · 이 영역 활동을 먼저 해요',
    );
    expect(
      domainStatusText(_domain(result, 'visuospatial')),
      '연습 권장 · 이 영역 활동을 먼저 해요',
    );
    expect(
      domainStatusText(_domain(result, 'processing_speed')),
      '이번 검사 기준에서 따로 권할 신호 없음',
    );
    expect(result.ruleFocusDomains, ['episodic_memory', 'visuospatial']);
  });

  test('activity plan starts with follow-up, then practice domains', () {
    final plan = ProgramJourneyPlan.compose(
      catalogue(),
      ScreeningResult.fromJson(
        ruleResult({
          'visuospatial': practiceLevel,
          'processing_speed': followUpLevel,
        }),
      ),
    );
    final order = plan.items.map((i) => i.domain).toList();
    final firstOther = order.indexWhere(
      (d) => d != 'processing_speed' && d != 'visuospatial',
    );
    final lastSpeed = order.lastIndexOf('processing_speed');
    final lastVisual = order.lastIndexOf('visuospatial');
    expect(order.first, 'processing_speed');
    expect(lastSpeed, lessThan(order.indexOf('visuospatial')));
    expect(lastVisual, lessThan(firstOther));
    // Other domains are still in the plan, after the flagged ones.
    expect(firstOther, isNot(-1));
  });
}
