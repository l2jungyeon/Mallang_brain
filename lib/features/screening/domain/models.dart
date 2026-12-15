import 'cdt_input.dart';
import 'audio_input.dart';
import 'q5_input.dart';

enum ScreeningTaskType {
  clockDrawing('clock_drawing'),
  pictureDescription('picture_description'),
  semanticFluency('semantic_fluency'),
  trailMakingB('trail_making_b'),
  delayedRecall('delayed_recall');

  const ScreeningTaskType(this.id);
  final String id;
  bool get isQ5Task => this == trailMakingB || this == delayedRecall;
  static ScreeningTaskType parse(Object? id) => values.firstWhere(
    (v) => v.id == id,
    orElse: () => throw FormatException('Unsupported task: $id'),
  );
}

enum JobStatus { queued, processing, succeeded, partial, failed, cancelled }

enum TaskStatus {
  pending,
  processing,
  succeeded,
  insufficientData,
  failed,
  skipped,
  interrupted,
  notEvaluated,
}

enum DomainStatus { evaluated, notEvaluated, insufficientData }

enum InputStatus { collecting, completed, interrupted, skipped, invalid }

T parseEnum<T extends Enum>(List<T> values, Object? value) => values.firstWhere(
  (v) =>
      v.name.replaceAllMapped(
        RegExp(r'[A-Z]'),
        (m) => '_${m[0]!.toLowerCase()}',
      ) ==
      value,
  orElse: () => throw FormatException('Unsupported status: $value'),
);

class TaskAttempt {
  TaskAttempt({
    required this.id,
    required this.type,
    this.protocolId = 'demo_three_tasks_v1',
  }) : startedAt = DateTime.now().toUtc();
  final String id;
  final ScreeningTaskType type;
  final String protocolId;
  final List<StepInput> steps = [];
  final DateTime startedAt;
  DateTime? endedAt;
  InputStatus status = InputStatus.collecting;
  CdtDrawingSnapshot? cdtDraft;
  CdtCapture? cdtInput;
  AudioCapture? audioInput;
  TmtBInput? tmtBInput;
  RecallInput? recallInput;
  RecallDetailInput? recallDetail;
  Map<String, Object?>? get q5Input =>
      tmtBInput?.toJson() ?? recallInput?.toJson();
  Map<String, Object?>? delayTiming;
  Map<String, Object?> toMetadataJson() => {
    'attempt_id': id,
    'task_type': type.id,
    'protocol_id': protocolId,
    'input_status': status.name,
    'steps': steps.map((s) => s.toJson()).toList(),
    if (delayTiming != null) 'delay_timing': delayTiming,
    if (cdtInput != null) 'cdt_metadata': cdtInput!.drawing.metadata,
    if (audioInput != null) 'audio_metadata': audioInput!.toJson(),
    'q5_input': ?q5Input,
  };
}

class StepInput {
  const StepInput({
    required this.stepId,
    required this.phase,
    required this.startedMs,
    required this.endedMs,
    required this.status,
  });
  final String stepId;
  final String phase;
  final int startedMs;
  final int endedMs;
  final InputStatus status;
  Map<String, Object?> toJson() => {
    'step_id': stepId,
    'phase': phase,
    'started_elapsed_ms': startedMs,
    'ended_elapsed_ms': endedMs,
    'input_status': status.name,
  };
}

class SessionInput {
  SessionInput(
    this.sessionId,
    List<TaskAttempt> attempts, {
    this.protocolId = 'demo_three_tasks_v1',
  }) : attempts = List.unmodifiable(attempts) {
    if (attempts.map((a) => a.type).toSet().length != attempts.length) {
      throw ArgumentError('One input per task required');
    }
  }
  final String sessionId;
  final String protocolId;
  final String schemaVersion = '1.0';
  final String analysisMode = 'mock';
  final List<TaskAttempt> attempts;
  Map<String, Object?> toMetadataJson() => {
    'schema_version': schemaVersion,
    'session_id': sessionId,
    'plan_id': protocolId,
    'analysis_mode': analysisMode,
    'expected_task_types': attempts.map((a) => a.type.id).toList(),
    'inputs': attempts.map((a) => a.toMetadataJson()).toList(),
  };
}

class TaskResult {
  const TaskResult(
    this.type,
    this.attemptId,
    this.status,
    this.rawScore,
    this.maxScore, {
    this.clientAttemptId,
    this.scoringSystem,
    this.modelVersion,
    this.metrics = const {},
    this.qualityFlags = const [],
    this.analysisMode = 'mock',
  });
  final ScreeningTaskType type;
  final String? attemptId;
  final TaskStatus status;
  final num? rawScore;
  final num? maxScore;
  final String? clientAttemptId, scoringSystem, modelVersion;
  final Map<String, dynamic> metrics;
  final List<String> qualityFlags;

  /// 'model': filled by a real server analyzer. 'mock': fixed demo row.
  final String analysisMode;
  bool get isModelResult => analysisMode == 'model';
}

/// Server snapshot modes this app understands.
const supportedAnalysisModes = {'mock', 'mixed'};

const domainIds = [
  'visuospatial',
  'executive_function',
  'language',
  'semantic_memory',
  'episodic_memory',
  'processing_speed',
  'attention',
];

bool isKnownDomain(String id) => domainIds.contains(id);

/// Server domain rules (backend/app/domain_rules.py). Levels, strongest first.
const domainRuleVersion = 'screening_rules_v1';
const followUpLevel = 'follow_up_suggested';
const practiceLevel = 'practice_suggested';
const noSignalLevel = 'no_signal';
const referenceLevel = 'reference_only';

class DomainResult {
  const DomainResult(
    this.id,
    this.status,
    this.level, {
    this.supportingTasks = const [],
    this.limitations = const [],
    this.mappingVersion,
  });
  final String id;
  final DomainStatus status;
  final String? level;
  final List<ScreeningTaskType> supportingTasks;
  final List<String> limitations;
  final String? mappingVersion;
}

class ProgramRecommendation {
  const ProgramRecommendation(this.programId, this.domainIds, this.reason);
  final String programId, reason;
  final List<String> domainIds;
  factory ProgramRecommendation.fromJson(Map<String, dynamic> json) {
    final domains = (json['domain_ids'] as List).cast<String>();
    if (domains.any((id) => !isKnownDomain(id))) {
      throw const FormatException('Unsupported recommendation domain');
    }
    return ProgramRecommendation(
      json['program_id'] as String,
      List.unmodifiable(domains),
      json['reason'] as String,
    );
  }
}

/// 서버로 보낼 입력이 하나도 없을 때(모든 검사를 건너뛰었을 때 등) 앱 안에서 만드는 '미평가' 결과.
ScreeningResult localNotEvaluatedResult({
  required String analysisId,
  required String sessionId,
  required String protocolId,
  List<TaskResult> tasks = const [],
}) => ScreeningResult(
  analysisId: analysisId,
  sessionId: sessionId,
  protocolId: protocolId,
  status: JobStatus.partial,
  tasks: List.unmodifiable(tasks),
  domains: List.unmodifiable([
    for (final id in domainIds)
      DomainResult(id, DomainStatus.notEvaluated, null),
  ]),
  guidelineStatus: 'succeeded',
  guideline: const {
    'provenance': 'local',
    'overall_summary': '평가한 검사가 없어 안내를 만들지 않았어요.\n준비되면 검사를 다시 해 보세요.',
    'domain_guidance': <Object>[],
    'task_notes': <Object>[],
    'limitations': ['건너뛰었거나 준비 중인 검사는 미평가로 표시해요.'],
    'next_steps': ['새 검사를 시작하면 결과와 안내를 볼 수 있어요.'],
  },
);

class ScreeningResult {
  ScreeningResult({
    required this.analysisId,
    required this.status,
    required this.tasks,
    required this.domains,
    required this.guidelineStatus,
    required this.guideline,
    this.sessionId,
    this.protocolId,
    this.recommendations = const [],
    this.guidelineErrorCode,
    this.resultRevision,
    this.analysisMode = 'mock',
    this.q5Result,
  });
  final String analysisId;
  final String analysisMode;
  final Q5Result? q5Result;

  /// Domains the server rules flagged, follow-up before practice. Activity
  /// plans put these first and still cover every other domain (training
  /// mainly helps the trained domain, so the rest are not dropped).
  List<String> get ruleFocusDomains => [
    for (final level in const [followUpLevel, practiceLevel])
      for (final d in domains)
        if (d.status == DomainStatus.evaluated &&
            d.mappingVersion == domainRuleVersion &&
            d.level == level)
          d.id,
  ];
  bool get hasModelResults =>
      q5Result?.positive != null || tasks.any((t) => t.isModelResult);
  final JobStatus status;
  final List<TaskResult> tasks;
  final List<DomainResult> domains;
  final String guidelineStatus;
  final Map<String, dynamic>? guideline;
  final String? sessionId, protocolId;
  final String? guidelineErrorCode, resultRevision;
  final List<ProgramRecommendation> recommendations;
  factory ScreeningResult.fromJson(
    Map<String, dynamic> json, {
    Iterable<ScreeningTaskType>? expectedTasks,
  }) {
    if (json['schema_version'] != '1.0' ||
        !supportedAnalysisModes.contains(json['analysis_mode'])) {
      throw const FormatException('Unsupported schema or analysis mode');
    }
    final status = parseEnum(JobStatus.values, json['status']);
    final tasks = (json['task_results'] as List).map((item) {
      final t = item as Map<String, dynamic>;
      final rowMode = t['analysis_mode'] ?? 'mock';
      if (rowMode != 'mock' && rowMode != 'model') {
        throw const FormatException('Unsupported task analysis mode');
      }
      return TaskResult(
        ScreeningTaskType.parse(t['task_type']),
        t['attempt_id'] as String?,
        parseEnum(TaskStatus.values, t['status']),
        t['raw_score'] as num?,
        t['max_score'] as num?,
        clientAttemptId: t['client_attempt_id'] as String?,
        scoringSystem: t['scoring_system'] as String?,
        modelVersion: t['model_version'] as String?,
        metrics: Map.unmodifiable(t['metrics'] as Map<String, dynamic>? ?? {}),
        qualityFlags: List.unmodifiable(
          (t['quality_flags'] as List? ?? []).cast<String>(),
        ),
        analysisMode: rowMode as String,
      );
    }).toList();
    if (tasks.map((t) => t.type).toSet().length != tasks.length) {
      throw const FormatException('Duplicate task');
    }
    final expected =
        expectedTasks?.toList() ??
        (json['expected_task_types'] as List? ??
                tasks.map((t) => t.type.id).toList())
            .map(ScreeningTaskType.parse)
            .toList();
    for (final type in expected) {
      if (!tasks.any((t) => t.type == type)) {
        tasks.add(TaskResult(type, null, TaskStatus.notEvaluated, null, null));
      }
    }
    final q5Result = switch (json['q5_result']) {
      null => null,
      final Map<String, dynamic> value => Q5Result.fromJson(value),
      _ => throw const FormatException('Invalid Q5 result'),
    };
    // A finished Q5 result is the evidence for TMT-B/recall domains; their
    // task rows themselves stay not evaluated (numbers only, no own score).
    final q5Evidence = q5Result?.followUpSuggested != null;
    final domains = (json['domains'] as List).map((item) {
      final d = item as Map<String, dynamic>;
      if (!domainIds.contains(d['domain_id'])) {
        throw const FormatException('Unsupported domain');
      }
      var state = parseEnum(DomainStatus.values, d['status']);
      final supports = (d['supporting_tasks'] as List? ?? [])
          .map(ScreeningTaskType.parse)
          .toList();
      // Rule domains (screening_rules_v1) may rest on the TMT-B/recall numbers
      // the app measured; those task rows have no score of their own.
      final measured =
          d['mapping_version'] == domainRuleVersion &&
          supports.any((t) => t.isQ5Task);
      if (state == DomainStatus.evaluated &&
          !measured &&
          !(q5Evidence && supports.any((t) => t.isQ5Task)) &&
          !tasks.any(
            (t) =>
                supports.contains(t.type) && t.status == TaskStatus.succeeded,
          )) {
        state =
            tasks.any(
              (t) =>
                  supports.contains(t.type) &&
                  t.status != TaskStatus.notEvaluated,
            )
            ? DomainStatus.insufficientData
            : DomainStatus.notEvaluated;
      }
      return DomainResult(
        d['domain_id'] as String,
        state,
        state == DomainStatus.evaluated ? d['level'] as String? : null,
        supportingTasks: List.unmodifiable(supports),
        limitations: List.unmodifiable(
          (d['limitations'] as List? ?? []).cast<String>(),
        ),
        mappingVersion: d['mapping_version'] as String?,
      );
    }).toList();
    if (domains.map((d) => d.id).toSet().length != domains.length) {
      throw const FormatException('Duplicate domain');
    }
    for (final id in domainIds) {
      if (!domains.any((d) => d.id == id)) {
        domains.add(DomainResult(id, DomainStatus.notEvaluated, null));
      }
    }
    final guidelineStatus = json['guideline_status'] as String;
    if (!['succeeded', 'failed', 'pending'].contains(guidelineStatus)) {
      throw const FormatException('Unsupported guideline status');
    }
    final guideline = json['guideline'] as Map<String, dynamic>?;
    if (guidelineStatus == 'succeeded') {
      if (guideline == null ||
          guideline['overall_summary'] is! String ||
          guideline['domain_guidance'] is! List ||
          guideline['limitations'] is! List ||
          guideline['next_steps'] is! List ||
          !['mock', 'llm'].contains(guideline['provenance'])) {
        throw const FormatException('Invalid demo guideline');
      }
      for (final row in guideline['domain_guidance'] as List) {
        if (row is! Map ||
            !domainIds.contains(row['domain_id']) ||
            row['text'] is! String) {
          throw const FormatException('Invalid domain guidance');
        }
      }
      for (final value in [
        ...guideline['limitations'] as List,
        ...guideline['next_steps'] as List,
      ]) {
        if (value is! String) {
          throw const FormatException('Invalid guideline text');
        }
      }
      if (guideline['provenance'] == 'llm') {
        if (guideline['provider'] != 'bedrock' ||
            guideline['model'] is! String ||
            (guideline['model'] as String).isEmpty ||
            !const [
              'mock',
              'mixed',
            ].contains(guideline['input_analysis_mode']) ||
            guideline['analysis_id'] != json['analysis_id'] ||
            guideline['result_revision'] != json['result_revision'] ||
            guideline['result_revision'] is! String ||
            !RegExp(r'^[a-f0-9]{64}$')
                .hasMatch(guideline['result_revision'] as String) ||
            // 서버가 프롬프트만 고쳐 버전을 올려도(v5·v6…) 앱이 설명을 버리지
            // 않도록 형식만 확인한다. 응답 모양은 schema_version 으로 확인.
            guideline['prompt_version'] is! String ||
            // v10 이상도 받는다(예전 식 v[2-9]\d* 는 v10·v11 을 버려 설명이
            // 영영 '작성 중'으로 남았다, 2026-11-28).
            !RegExp(
              r'^(mock_guideline_ko_v1|result_guideline_ko_v([2-9]|[1-9]\d+))$',
            ).hasMatch(guideline['prompt_version'] as String) ||
            guideline['schema_version'] != '1.0' ||
            guideline['task_notes'] is! List) {
          throw const FormatException('Invalid LLM guideline provenance');
        }
        for (final row in guideline['task_notes'] as List) {
          if (row is! Map || row['text'] is! String) {
            throw const FormatException('Invalid task note');
          }
          ScreeningTaskType.parse(row['task_type']);
        }
      }
    }
    return ScreeningResult(
      analysisId: json['analysis_id'] as String,
      analysisMode: json['analysis_mode'] as String,
      q5Result: q5Result,
      status:
          status == JobStatus.succeeded &&
              tasks.any(
                (t) =>
                    t.status != TaskStatus.succeeded &&
                    !(t.type.isQ5Task &&
                        t.status == TaskStatus.notEvaluated &&
                        q5Result?.positive != null),
              )
          ? JobStatus.partial
          : status,
      tasks: List.unmodifiable(tasks),
      domains: List.unmodifiable(domains),
      guidelineStatus: guidelineStatus,
      guideline: guideline,
      sessionId: json['session_id'] as String?,
      guidelineErrorCode: json['guideline_error_code'] as String?,
      resultRevision: json['result_revision'] as String?,
      protocolId: json['protocol_id'] as String?,
      recommendations: List.unmodifiable(
        (json['recommendations'] as List? ?? []).map(
          (row) => ProgramRecommendation.fromJson(row as Map<String, dynamic>),
        ),
      ),
    );
  }
}
