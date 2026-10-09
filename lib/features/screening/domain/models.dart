import 'cdt_input.dart';
import 'audio_input.dart';

enum ScreeningTaskType {
  clockDrawing('clock_drawing'),
  pictureDescription('picture_description'),
  semanticFluency('semantic_fluency'),
  trailMakingB('trail_making_b'),
  delayedRecall('delayed_recall');

  const ScreeningTaskType(this.id);
  final String id;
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
    this.maxScore,
  );
  final ScreeningTaskType type;
  final String? attemptId;
  final TaskStatus status;
  final num? rawScore;
  final num? maxScore;
}

const domainIds = [
  'visuospatial',
  'executive_function',
  'language',
  'semantic_memory',
  'episodic_memory',
  'processing_speed',
  'attention',
];

class DomainResult {
  const DomainResult(this.id, this.status, this.level);
  final String id;
  final DomainStatus status;
  final String? level;
}

class ScreeningResult {
  ScreeningResult({
    required this.analysisId,
    required this.status,
    required this.tasks,
    required this.domains,
    required this.guidelineStatus,
    required this.guideline,
  });
  final String analysisId;
  final JobStatus status;
  final List<TaskResult> tasks;
  final List<DomainResult> domains;
  final String guidelineStatus;
  final Map<String, dynamic>? guideline;
  factory ScreeningResult.fromJson(
    Map<String, dynamic> json, {
    Iterable<ScreeningTaskType>? expectedTasks,
  }) {
    if (json['schema_version'] != '1.0' || json['analysis_mode'] != 'mock') {
      throw const FormatException('Unsupported schema or analysis mode');
    }
    final status = parseEnum(JobStatus.values, json['status']);
    final tasks = (json['task_results'] as List).map((item) {
      final t = item as Map<String, dynamic>;
      return TaskResult(
        ScreeningTaskType.parse(t['task_type']),
        t['attempt_id'] as String?,
        parseEnum(TaskStatus.values, t['status']),
        t['raw_score'] as num?,
        t['max_score'] as num?,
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
    final domains = (json['domains'] as List).map((item) {
      final d = item as Map<String, dynamic>;
      if (!domainIds.contains(d['domain_id'])) {
        throw const FormatException('Unsupported domain');
      }
      var state = parseEnum(DomainStatus.values, d['status']);
      final supports = (d['supporting_tasks'] as List? ?? [])
          .map(ScreeningTaskType.parse)
          .toList();
      if (state == DomainStatus.evaluated &&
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
    return ScreeningResult(
      analysisId: json['analysis_id'] as String,
      status:
          status == JobStatus.succeeded &&
              tasks.any((t) => t.status != TaskStatus.succeeded)
          ? JobStatus.partial
          : status,
      tasks: List.unmodifiable(tasks),
      domains: List.unmodifiable(domains),
      guidelineStatus: guidelineStatus,
      guideline: json['guideline'] as Map<String, dynamic>?,
    );
  }
}
