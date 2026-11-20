import 'models.dart';

enum ScreeningPhase { single, learning, intermediate, recall }

class ScreeningStep {
  const ScreeningStep({
    required this.stepId,
    required this.taskType,
    required this.phase,
    required this.protocolId,
    this.requires = const [],
  });
  final String stepId;
  final ScreeningTaskType taskType;
  final ScreeningPhase phase;
  final String protocolId;
  final List<String> requires;
}

class ScreeningPlan {
  const ScreeningPlan({
    required this.id,
    required this.steps,
    this.demoOnly = false,
    this.allowPlaceholderSteps = false,
    this.delayProtocol = const DelayProtocol(),
  });
  final String id;
  final List<ScreeningStep> steps;
  final bool demoOnly;
  final bool allowPlaceholderSteps;
  final DelayProtocol delayProtocol;
  Set<ScreeningTaskType> get taskTypes => steps.map((s) => s.taskType).toSet();
  int get taskCount => taskTypes.length;
}

class ScreeningCapability {
  const ScreeningCapability({
    required this.taskType,
    required this.phases,
    required this.inputReady,
    required this.analysisReady,
    this.placeholder = false,
  });
  final ScreeningTaskType taskType;
  final Set<ScreeningPhase> phases;
  final bool inputReady;
  final bool analysisReady;
  final bool placeholder;
}

const screeningCapabilities = <ScreeningCapability>[
  ScreeningCapability(
    taskType: ScreeningTaskType.clockDrawing,
    phases: {ScreeningPhase.single},
    inputReady: true,
    analysisReady: true,
  ),
  ScreeningCapability(
    taskType: ScreeningTaskType.pictureDescription,
    placeholder: false,
    phases: {ScreeningPhase.single},
    inputReady: true,
    analysisReady: true,
  ),
  ScreeningCapability(
    taskType: ScreeningTaskType.semanticFluency,
    placeholder: false,
    phases: {ScreeningPhase.single},
    inputReady: true,
    analysisReady: true,
  ),
  ScreeningCapability(
    taskType: ScreeningTaskType.trailMakingB,
    phases: {},
    inputReady: false,
    analysisReady: false,
  ),
  ScreeningCapability(
    taskType: ScreeningTaskType.delayedRecall,
    phases: {},
    inputReady: false,
    analysisReady: false,
  ),
];

class ScreeningPlanValidation {
  const ScreeningPlanValidation(this.plan, this.errors);
  final ScreeningPlan plan;
  final List<String> errors;
  bool get canStart => errors.isEmpty;
}

ScreeningPlanValidation validateScreeningPlan(ScreeningPlan plan) {
  final errors = <String>[];
  if (plan.steps.isEmpty) errors.add('Empty plan');
  errors.addAll(validateStructure(plan));
  final ids = <String>{};
  for (final step in plan.steps) {
    if (!ids.add(step.stepId)) errors.add('중복 stepId: ${step.stepId}');
    final capability = screeningCapabilities.firstWhere(
      (c) => c.taskType == step.taskType,
    );
    final placeholderAllowed =
        plan.demoOnly &&
        plan.allowPlaceholderSteps &&
        ((step.taskType == ScreeningTaskType.trailMakingB &&
                step.phase == ScreeningPhase.single) ||
            (step.taskType == ScreeningTaskType.delayedRecall &&
                {
                  ScreeningPhase.learning,
                  ScreeningPhase.recall,
                }.contains(step.phase)));
    if (!capability.phases.contains(step.phase) && !placeholderAllowed) {
      errors.add('${step.taskType.id} ${step.phase.name} 입력 미구현');
    }
    if ((!capability.inputReady || !capability.analysisReady) &&
        !placeholderAllowed) {
      errors.add('${step.taskType.id} capability 미지원');
    }
    if (step.phase == ScreeningPhase.recall && step.requires.isEmpty) {
      errors.add('회상 단계에는 학습 선행 조건이 필요합니다');
    }
  }
  return ScreeningPlanValidation(plan, List.unmodifiable(errors));
}

List<String> validateStructure(ScreeningPlan plan) {
  final errors = <String>[];
  final delay = plan.delayProtocol;
  if ([
        delay.targetMs,
        delay.minimumMs,
        delay.maximumMs,
      ].any((v) => v != null && v < 0) ||
      (delay.minimumMs != null &&
          delay.maximumMs != null &&
          delay.minimumMs! > delay.maximumMs!)) {
    errors.add('Invalid delay protocol');
  }
  final previous = <String, ScreeningStep>{};
  final protocols = <ScreeningTaskType, String>{};
  final phases = <ScreeningTaskType, Set<ScreeningPhase>>{};
  for (final step in plan.steps) {
    if ((step.phase == ScreeningPhase.learning ||
            step.phase == ScreeningPhase.recall) &&
        step.taskType != ScreeningTaskType.delayedRecall) {
      errors.add('Learning/recall belongs to delayed recall');
    }
    if (step.stepId.isEmpty ||
        step.protocolId.isEmpty ||
        previous.containsKey(step.stepId)) {
      errors.add('Invalid step identity');
    }
    if (step.requires.any((id) => !previous.containsKey(id))) {
      errors.add('Prerequisite must precede step');
    }
    if (step.phase == ScreeningPhase.recall &&
        !step.requires.any(
          (id) =>
              previous[id]?.taskType == step.taskType &&
              previous[id]?.phase == ScreeningPhase.learning,
        )) {
      errors.add('Recall requires preceding learning');
    }
    if (protocols.containsKey(step.taskType) &&
        protocols[step.taskType] != step.protocolId) {
      errors.add('Task protocol mismatch');
    }
    protocols[step.taskType] = step.protocolId;
    final seen = phases.putIfAbsent(step.taskType, () => {});
    if (!seen.add(step.phase) ||
        (seen.contains(ScreeningPhase.single) && seen.length > 1)) {
      errors.add('Duplicate task phase');
    }
    previous[step.stepId] = step;
  }
  final recallPhases = phases[ScreeningTaskType.delayedRecall];
  if (recallPhases != null &&
      (!recallPhases.contains(ScreeningPhase.learning) ||
          !recallPhases.contains(ScreeningPhase.recall))) {
    errors.add('Delayed recall requires learning and recall');
  }
  return errors;
}

/// Unspecified by default; values supplied by a future approved/demo protocol.
class DelayProtocol {
  const DelayProtocol({this.targetMs, this.minimumMs, this.maximumMs});
  final int? targetMs;
  final int? minimumMs;
  final int? maximumMs;
}

/// Pure in-memory structural runner, not an input screen or analysis capability.
class ScreeningExecution {
  ScreeningExecution(
    this.plan,
    this.clock, {
    this.delayProtocol = const DelayProtocol(),
  }) : _origin = clock.elapsedMs {
    if (plan.steps.isEmpty || validateStructure(plan).isNotEmpty) {
      throw ArgumentError('Invalid plan structure');
    }
    _begin();
  }
  final ScreeningPlan plan;
  final MonotonicClock clock;
  final DelayProtocol delayProtocol;
  final int _origin;
  int _index = 0;
  int get index => _index;
  int _startedMs = 0;
  final Map<String, StepInput> _completed = {};
  List<StepInput> get completed => List.unmodifiable(_completed.values);
  final Set<ScreeningTaskType> _skippedTypes = {};
  final Map<String, StepInput> _skippedSteps = {};

  /// 사용자가 건너뛴 검사. 서버로 보내지 않고 결과에는 '건너뜀'으로 남는다.
  Set<ScreeningTaskType> get skippedTypes => Set.unmodifiable(_skippedTypes);
  List<StepInput> get skipped => List.unmodifiable(_skippedSteps.values);
  Map<ScreeningTaskType, List<StepInput>> get groupedInputs => {
    for (final type in plan.taskTypes)
      type: List.unmodifiable(
        plan.steps
            .where(
              (s) => s.taskType == type && _completed.containsKey(s.stepId),
            )
            .map((s) => _completed[s.stepId]!),
      ),
  };
  ScreeningStep? get current =>
      index < plan.steps.length ? plan.steps[index] : null;
  double get progress => index / plan.steps.length;
  bool get isComplete => current == null;
  DelayedRecallTiming? timing;
  int get elapsedMs => clock.elapsedMs - _origin;
  StepInput? currentReceipt(InputStatus status) {
    final step = current;
    return step == null
        ? null
        : StepInput(
            stepId: step.stepId,
            phase: step.phase.name,
            startedMs: _startedMs,
            endedMs: elapsedMs,
            status: status,
          );
  }

  void restartCurrent() {
    _startedMs = elapsedMs;
  }

  void _begin() {
    final step = current;
    if (step == null) return;
    if (!step.requires.every(
      (id) => _completed[id]?.status == InputStatus.completed,
    )) {
      throw StateError('Prerequisite not completed');
    }
    _startedMs = elapsedMs;
    if (step.phase == ScreeningPhase.recall) {
      if (timing == null) throw StateError('Learning not completed');
      timing!.recallStartedMs ??= elapsedMs;
    }
  }

  StepInput? complete(String expectedStepId) {
    final step = current;
    if (step == null || step.stepId != expectedStepId) return null;
    final receipt = StepInput(
      stepId: step.stepId,
      phase: step.phase.name,
      startedMs: _startedMs,
      endedMs: elapsedMs,
      status: InputStatus.completed,
    );
    _completed[step.stepId] = receipt;
    if (step.phase == ScreeningPhase.learning) {
      timing = DelayedRecallTiming(
        learningCompletedMs: elapsedMs,
        protocol: delayProtocol,
      );
    }
    _advance();
    return receipt;
  }

  /// Skips the current task, and any later step of the same task (e.g. recall after learning).
  StepInput? skip(String expectedStepId) {
    final step = current;
    if (step == null || step.stepId != expectedStepId) return null;
    _skippedTypes.add(step.taskType);
    final receipt = StepInput(
      stepId: step.stepId,
      phase: step.phase.name,
      startedMs: _startedMs,
      endedMs: elapsedMs,
      status: InputStatus.skipped,
    );
    _skippedSteps[step.stepId] = receipt;
    _advance();
    return receipt;
  }

  void _advance() {
    _index++;
    while (current != null && _skippedTypes.contains(current!.taskType)) {
      final step = current!;
      _skippedSteps[step.stepId] = StepInput(
        stepId: step.stepId,
        phase: step.phase.name,
        startedMs: elapsedMs,
        endedMs: elapsedMs,
        status: InputStatus.skipped,
      );
      _index++;
    }
    _begin();
  }

  SessionInput buildInput(String sessionId, List<TaskAttempt> attempts) {
    if (!isComplete) throw StateError('Plan incomplete');
    final selected = <TaskAttempt>[];
    for (final type in plan.taskTypes) {
      if (_skippedTypes.contains(type)) continue;
      final matching = attempts
          .where((a) => a.type == type && a.status == InputStatus.completed)
          .toList();
      if (matching.length != 1) {
        throw StateError('Exactly one completed task input required');
      }
      final attempt = matching.single;
      final expected = plan.steps.where((s) => s.taskType == type).toList();
      if (attempt.protocolId != expected.first.protocolId ||
          attempt.steps.length != expected.length ||
          !expected.every(
            (s) => attempt.steps.any(
              (r) =>
                  r.stepId == s.stepId &&
                  r.phase == s.phase.name &&
                  r.status == InputStatus.completed,
            ),
          )) {
        throw StateError('Step input mismatch');
      }
      selected.add(attempt);
    }
    return SessionInput(sessionId, selected, protocolId: plan.id);
  }
}

const defaultScreeningPlan = ScreeningPlan(
  id: 'demo_three_tasks_v1',
  steps: [
    ScreeningStep(
      stepId: 'cdt',
      taskType: ScreeningTaskType.clockDrawing,
      phase: ScreeningPhase.single,
      protocolId: 'demo_cdt_v1',
    ),
    ScreeningStep(
      stepId: 'picture_description',
      taskType: ScreeningTaskType.pictureDescription,
      phase: ScreeningPhase.single,
      protocolId: 'demo_picture_audio_v1',
    ),
    ScreeningStep(
      stepId: 'semantic_fluency',
      taskType: ScreeningTaskType.semanticFluency,
      phase: ScreeningPhase.single,
      protocolId: 'demo_fluency_audio_v1',
    ),
  ],
);

const fiveTaskStructurePlan = ScreeningPlan(
  id: 'demo_five_tasks_structure_v1',
  demoOnly: true,
  steps: [
    ScreeningStep(
      stepId: 'delayed_recall_learning',
      taskType: ScreeningTaskType.delayedRecall,
      phase: ScreeningPhase.learning,
      protocolId: 'demo_delayed_recall_v1',
    ),
    ScreeningStep(
      stepId: 'cdt',
      taskType: ScreeningTaskType.clockDrawing,
      phase: ScreeningPhase.single,
      protocolId: 'demo_cdt_v1',
    ),
    ScreeningStep(
      stepId: 'picture_description',
      taskType: ScreeningTaskType.pictureDescription,
      phase: ScreeningPhase.single,
      protocolId: 'demo_picture_audio_v1',
    ),
    ScreeningStep(
      stepId: 'semantic_fluency',
      taskType: ScreeningTaskType.semanticFluency,
      phase: ScreeningPhase.single,
      protocolId: 'demo_fluency_audio_v1',
    ),
    ScreeningStep(
      stepId: 'trail_making_b',
      taskType: ScreeningTaskType.trailMakingB,
      phase: ScreeningPhase.single,
      protocolId: 'demo_tmt_b_v1',
    ),
    ScreeningStep(
      stepId: 'delayed_recall_recall',
      taskType: ScreeningTaskType.delayedRecall,
      phase: ScreeningPhase.recall,
      protocolId: 'demo_delayed_recall_v1',
      requires: ['delayed_recall_learning'],
    ),
  ],
);

final fiveTaskRuntimePlan = ScreeningPlan(
  id: 'demo_five_tasks_runtime_v1',
  demoOnly: true,
  allowPlaceholderSteps: true,
  steps: fiveTaskStructurePlan.steps,
);

abstract class MonotonicClock {
  int get elapsedMs;
}

class StopwatchMonotonicClock implements MonotonicClock {
  StopwatchMonotonicClock() : _watch = Stopwatch()..start();
  final Stopwatch _watch;
  @override
  int get elapsedMs => _watch.elapsedMilliseconds;
}

class DelayedRecallTiming {
  DelayedRecallTiming({
    required this.learningCompletedMs,
    this.recallStartedMs,
    this.protocol = const DelayProtocol(),
  });
  final int learningCompletedMs;
  int? recallStartedMs;
  final DelayProtocol protocol;
  int? get actualDelayMs =>
      recallStartedMs == null ? null : recallStartedMs! - learningCompletedMs;
  bool get hasRange => protocol.minimumMs != null || protocol.maximumMs != null;
  bool? get outOfRange {
    final delay = actualDelayMs;
    if (!hasRange || delay == null) return null;
    return (protocol.minimumMs != null && delay < protocol.minimumMs!) ||
        (protocol.maximumMs != null && delay > protocol.maximumMs!);
  }
}
