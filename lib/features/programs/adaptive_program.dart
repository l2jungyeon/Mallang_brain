import 'dart:math' as math;

import '../screening/domain/models.dart';
import 'preview/quiz_preview_content.dart';
import 'preview/quiz_preview_controller.dart';
import 'training_catalog.dart';
import 'program_repository.dart';

/// Product configuration, not clinical thresholds or a validated prescription.
class ProgramPolicy {
  const ProgramPolicy({
    this.targetSeconds = 900,
    this.minimumTypes = 7,
    this.maximumTypes = 12,
    this.window = 5,
    this.promoteMaxErrorRate = 0.2,
    this.promoteWindows = 2,
    this.lowerMinErrorRate = 0.6,
    this.minimumGo = 2,
    this.minimumNoGo = 2,
  }) : assert(targetSeconds > 0),
       assert(minimumTypes > 0),
       assert(maximumTypes >= minimumTypes),
       assert(window > 0),
       assert(
         promoteMaxErrorRate >= 0 && promoteMaxErrorRate < lowerMinErrorRate,
       ),
       assert(lowerMinErrorRate <= 1),
       assert(promoteWindows > 0),
       assert(minimumGo > 0),
       assert(minimumNoGo > 0);
  final int maximumTypes;
  final int targetSeconds,
      minimumTypes,
      window,
      promoteWindows,
      minimumGo,
      minimumNoGo;
  final double promoteMaxErrorRate, lowerMinErrorRate;
  String get version => 'multidomain_error_rate_v2';
}

class ProgramActivity {
  const ProgramActivity(
    this.kind,
    this.domain,
    this.skills, {
    this.maxLevel = 2,
    this.estimatedSeconds = 100,
    this.trials = 6,
  });
  final PreviewKind kind;
  final String domain;
  final List<String> skills;
  final int maxLevel, estimatedSeconds, trials;
  String get id => kind.name;
  bool get inhibition => {
    PreviewKind.goNoGo,
    PreviewKind.continuousAttention,
    PreviewKind.vigilance,
  }.contains(kind);
  bool get deferredMemory => kind == PreviewKind.freeRecall;
  QuizPreviewSpec get spec =>
      [...quizPreviewSpecs, ...trainingSpecs].firstWhere((s) => s.kind == kind);
  String get contentVersion => 'ko_training_2026_10_v1';
  String get locale => 'ko-KR';
  String get license {
    final rows = TrainingCatalog.of(kind);
    return rows.isEmpty
        ? 'App-authored; project MIT and retained source notices'
        : rows.map((e) => e['license']['spdx'] as String).toSet().join(', ');
  }

  List<String> get sourcePaths => spec.sourcePaths;
  String get provenance => TrainingCatalog.of(kind).isEmpty
      ? 'Own Korean practice; retained nonverbal task rules'
      : 'Selected local Korean pack; per-item source and license retained';
}

const programActivities = [
  ProgramActivity(
    PreviewKind.pictureNaming,
    'language',
    ['lexical_retrieval'],
    maxLevel: 0,
    trials: 2,
  ),
  ProgramActivity(PreviewKind.pictureChoice, 'language', [
    'word_picture_matching',
  ]),
  ProgramActivity(PreviewKind.sentenceRoles, 'language', [
    'sentence_comprehension',
  ], maxLevel: 1),
  ProgramActivity(PreviewKind.categoryChoice, 'semantic_memory', [
    'categorization',
  ]),
  ProgramActivity(
    PreviewKind.storyRecall,
    'episodic_memory',
    ['story_memory'],
    maxLevel: 1,
    trials: 2,
    estimatedSeconds: 140,
  ),
  ProgramActivity(PreviewKind.gridCopy, 'visuospatial', ['construction']),
  ProgramActivity(PreviewKind.netPuzzle, 'visuospatial', [
    'spatial_planning',
  ], trials: 2),
  ProgramActivity(PreviewKind.ruleSwitch, 'executive_function', [
    'rule_switching',
  ]),
  ProgramActivity(PreviewKind.visualSearch, 'attention', ['visual_search']),
  ProgramActivity(PreviewKind.mentalRotation, 'visuospatial', ['rotation']),
  ProgramActivity(PreviewKind.matrixRotation, 'visuospatial', [
    'spatial_memory',
    'rotation',
  ]),
  ProgramActivity(PreviewKind.corsi, 'visuospatial', ['sequence_memory']),
  ProgramActivity(PreviewKind.tower, 'executive_function', ['planning']),
  ProgramActivity(PreviewKind.stroop, 'executive_function', ['inhibition']),
  ProgramActivity(
    PreviewKind.goNoGo,
    'executive_function',
    ['inhibition'],
    maxLevel: 1,
    trials: 8,
  ),
  ProgramActivity(PreviewKind.heartsFlowers, 'executive_function', [
    'rule_switching',
  ]),
  ProgramActivity(PreviewKind.flanker, 'attention', ['interference_control']),
  ProgramActivity(PreviewKind.analogy, 'language', [
    'semantic_relation',
  ], maxLevel: 1),
  ProgramActivity(PreviewKind.lexical, 'language', [
    'word_recognition',
  ], maxLevel: 1),
  ProgramActivity(PreviewKind.trivia, 'semantic_memory', [
    'semantic_retrieval',
  ], maxLevel: 1),
  ProgramActivity(
    PreviewKind.freeRecall,
    'episodic_memory',
    ['delayed_recall'],
    estimatedSeconds: 120,
    trials: 1,
  ),
  ProgramActivity(PreviewKind.pairedRecall, 'episodic_memory', [
    'associative_memory',
  ], trials: 4),
  ProgramActivity(PreviewKind.recognition, 'episodic_memory', [
    'recognition',
    'semantic_association',
  ], trials: 4),
  ProgramActivity(PreviewKind.simpleReaction, 'processing_speed', [
    'response_initiation',
  ], maxLevel: 0),
  ProgramActivity(PreviewKind.choiceReaction, 'processing_speed', [
    'response_selection',
  ], maxLevel: 1),
  ProgramActivity(PreviewKind.digitSymbol, 'processing_speed', [
    'symbol_matching',
  ]),
  ProgramActivity(PreviewKind.continuousAttention, 'attention', [
    'sustained_attention',
    'inhibition',
  ], trials: 8),
  ProgramActivity(PreviewKind.vigilance, 'attention', [
    'target_detection',
  ], trials: 8),
  ProgramActivity(PreviewKind.spatialCue, 'attention', ['spatial_attention']),
];

/// 시연용 회차의 6유형(2026-11-29, 29유형 실제 화면을 렌더링해 비교해 고름).
/// 기준: 자동 채점, 두 버튼 중 하나를 누르는 터치 응답(글자 입력 없음), 안내 한 줄로
/// 이해됨, 작은 화면에서 겹침 없음, 서로 다른 6개 영역. 일화기억은 빠졌다 — 자유
/// 회상·단어쌍은 글자 입력, 이야기 기억은 지문 문장 다듬기 전.
const showcaseKinds = [
  PreviewKind.categoryChoice, // 생활 분류 · 의미기억(그림)
  PreviewKind.stroop, // 글씨 색 고르기 · 집행기능
  PreviewKind.corsi, // 공간 순서 기억 · 시공간·작업기억
  PreviewKind.analogy, // 관계 유추 · 언어
  PreviewKind.flanker, // 가운데 화살표 · 주의
  PreviewKind.digitSymbol, // 숫자·기호 대응 · 처리속도
];

const taskPracticeDomains = <ScreeningTaskType, Set<String>>{
  ScreeningTaskType.clockDrawing: {'visuospatial', 'executive_function'},
  ScreeningTaskType.pictureDescription: {'language', 'semantic_memory'},
  ScreeningTaskType.semanticFluency: {
    'language',
    'semantic_memory',
    'executive_function',
  },
  ScreeningTaskType.trailMakingB: {
    'executive_function',
    'attention',
    'processing_speed',
  },
  ScreeningTaskType.delayedRecall: {'episodic_memory'},
};

enum ProgramBlockPhase { activity, learning, recall }

class ProgramBlock {
  const ProgramBlock(
    this.id,
    this.activity, {
    this.phase = ProgramBlockPhase.activity,
    this.requires,
    this.memoryKey,
    this.trialCount,
  });
  final String id;
  final ProgramActivity activity;
  final ProgramBlockPhase phase;
  final String? requires, memoryKey;
  final int? trialCount;
  int get effectiveTrials => trialCount ?? activity.trials;
}

class AdaptiveProgramPlan {
  AdaptiveProgramPlan(
    this.blocks,
    this.focusDomains,
    this.expectedSeconds, {
    this.analysisId,
    this.demo = true,
    this.showcase = false,
  });
  final List<ProgramBlock> blocks;
  final Set<String> focusDomains;
  final int expectedSeconds;
  final String? analysisId;
  final bool demo;

  /// 시연용 회차(고른 유형 한 문제씩). 평소 회차와 기록·화면 흐름을 나눈다.
  final bool showcase;

  /// 시연용: [kinds] 의 활동 유형을 그 순서대로 한 문제씩만. 미뤄서 떠올리는 기억
  /// 활동이 들어 있으면 처음에 학습·마지막에 회상한다. 발표용 제품 구성이며 임상
  /// 프로토콜·처방이 아니다.
  static AdaptiveProgramPlan showcasePlan({
    List<ProgramActivity> activities = programActivities,
    List<PreviewKind> kinds = showcaseKinds,
    int secondsPerActivity = 20,
  }) {
    final ordered = [
      for (final k in kinds.toSet())
        ...activities.where((a) => a.kind == k).take(1),
    ];
    if (ordered.isEmpty) throw StateError('No supported program content');
    final blocks = <ProgramBlock>[];
    final recalls = <ProgramBlock>[];
    for (final a in ordered) {
      final id = 'showcase_${a.id}';
      if (a.deferredMemory) {
        blocks.insert(
          0,
          ProgramBlock(
            '${id}_learn',
            a,
            phase: ProgramBlockPhase.learning,
            memoryKey: id,
          ),
        );
        recalls.add(
          ProgramBlock(
            '${id}_recall',
            a,
            phase: ProgramBlockPhase.recall,
            requires: '${id}_learn',
            memoryKey: id,
          ),
        );
      } else {
        blocks.add(ProgramBlock(id, a, trialCount: 1));
      }
    }
    blocks.addAll(recalls);
    return AdaptiveProgramPlan(
      List.unmodifiable(blocks),
      const {},
      ordered.length * secondsPerActivity,
      showcase: true,
    );
  }

  static AdaptiveProgramPlan compose(
    List<ProgramSummary> catalogue,
    ScreeningResult? result,
    ProgramHistoryRepository history, {
    ProgramPolicy policy = const ProgramPolicy(),
    List<ProgramActivity> activities = programActivities,
  }) {
    final supported = catalogue.expand((p) => p.domains).toSet();
    final available = activities
        .where((a) => supported.contains(a.domain))
        .toList();
    if (available.isEmpty) throw StateError('No supported program content');
    final successful =
        result?.tasks
            .where((t) => t.status == TaskStatus.succeeded)
            .map((t) => t.type)
            .toSet() ??
        <ScreeningTaskType>{};
    final evaluated =
        result?.domains
            .where(
              (d) =>
                  d.status == DomainStatus.evaluated &&
                  d.supportingTasks.any(successful.contains),
            )
            .toList() ??
        <DomainResult>[];
    final focus = <String>{...?result?.ruleFocusDomains};
    for (final d in evaluated) {
      if (d.level == 'demo_practice_suggested' &&
          d.supportingTasks.any(
            (task) =>
                successful.contains(task) &&
                (taskPracticeDomains[task]?.contains(d.id) ?? false),
          )) {
        focus.add(d.id);
      }
    }
    for (final r in result?.recommendations ?? <ProgramRecommendation>[]) {
      for (final p in catalogue.where((p) => p.id == r.programId)) {
        focus.addAll(
          r.domainIds.where(
            (id) =>
                p.domains.contains(id) &&
                evaluated.any(
                  (d) =>
                      d.id == id &&
                      d.supportingTasks.any(
                        (task) =>
                            successful.contains(task) &&
                            (taskPracticeDomains[task]?.contains(id) ?? false),
                      ),
                ),
          ),
        );
      }
    }
    final selected = <ProgramActivity>[];
    int estimate(ProgramActivity a) => history.estimateSeconds(a);
    void add(ProgramActivity a) {
      if (!selected.contains(a)) selected.add(a);
    }

    // Cover domains first; rotate the chosen type over successive sessions.
    final domains = [...focus, ...supported.where((d) => !focus.contains(d))];
    for (final d in domains) {
      final candidates = available.where((a) => a.domain == d).toList()
        ..sort(
          (a, b) =>
              history.exposures(a.kind).compareTo(history.exposures(b.kind)),
        );
      if (candidates.isNotEmpty) add(candidates.first);
    }
    int seconds() => selected.fold(0, (n, a) => n + estimate(a));
    // Remaining budget favours focus domains, while every block is a distinct type.
    final remaining = available.where((a) => !selected.contains(a)).toList()
      ..sort((a, b) {
        final pa = focus.contains(a.domain) ? 0 : 1;
        final pb = focus.contains(b.domain) ? 0 : 1;
        final c = pa.compareTo(pb);
        return c != 0
            ? c
            : history.exposures(a.kind).compareTo(history.exposures(b.kind));
      });
    for (final a in remaining) {
      if (selected.length >= policy.maximumTypes) break;
      if (seconds() + estimate(a) <= policy.targetSeconds ||
          selected.length < policy.minimumTypes) {
        add(a);
      }
    }
    // Shorten blocks for slower users instead of imposing a wall-clock deadline.
    final counts = {for (final a in selected) a: a.trials};
    int blockEstimate(ProgramActivity a) => a.deferredMemory
        ? estimate(a)
        : (30 + (estimate(a) - 30) * counts[a]! / a.trials).ceil();
    int adjustedSeconds() => selected.fold(0, (n, a) => n + blockEstimate(a));
    while (adjustedSeconds() > policy.targetSeconds) {
      final reducible =
          selected.where((a) => counts[a]! > 1 && !a.deferredMemory).toList()
            ..sort((a, b) {
              final pa = focus.contains(a.domain) ? 1 : 0;
              final pb = focus.contains(b.domain) ? 1 : 0;
              return pa != pb
                  ? pa.compareTo(pb)
                  : blockEstimate(b).compareTo(blockEstimate(a));
            });
      if (reducible.isEmpty) break;
      counts[reducible.first] = counts[reducible.first]! - 1;
    }
    final blocks = <ProgramBlock>[];
    ProgramBlock? recall;
    for (final a in selected) {
      final id = 'block_${a.id}';
      if (a.deferredMemory) {
        blocks.insert(
          0,
          ProgramBlock(
            '${id}_learn',
            a,
            phase: ProgramBlockPhase.learning,
            memoryKey: id,
          ),
        );
        recall = ProgramBlock(
          '${id}_recall',
          a,
          phase: ProgramBlockPhase.recall,
          requires: '${id}_learn',
          memoryKey: id,
        );
      } else {
        blocks.add(ProgramBlock(id, a, trialCount: counts[a]));
      }
    }
    if (recall != null) blocks.add(recall);
    return AdaptiveProgramPlan(
      List.unmodifiable(blocks),
      Set.unmodifiable(focus),
      adjustedSeconds(),
      analysisId: result?.analysisId,
    );
  }
}

class PracticeRecord {
  const PracticeRecord({
    required this.id,
    required this.sessionId,
    required this.blockId,
    required this.kind,
    required this.observation,
  });
  final String id, sessionId, blockId;
  final PreviewKind kind;
  final PreviewObservation observation;
  bool? get success => observation.expectedRecall != null
      ? observation.recalled == null
            ? null
            : observation.recalled == observation.expectedRecall &&
                  observation.intrusions == 0
      : observation.correct;
}

abstract class ProgramHistoryRepository {
  DifficultyState get difficultyState;
  int level(PreviewKind kind);
  void setLevel(ProgramActivity activity, int level);
  List<PracticeRecord> records(PreviewKind kind);
  bool append(PracticeRecord record);
  int exposures(PreviewKind kind);
  int estimateSeconds(ProgramActivity activity);
  void finishBlock(String id, ProgramActivity activity, int seconds);
}

/// Deliberately process-memory only. No raw typed answers or screening assets.
class MemoryProgramHistoryRepository implements ProgramHistoryRepository {
  static final shared = MemoryProgramHistoryRepository();
  final _levels = <PreviewKind, int>{};
  final _records = <String, PracticeRecord>{};
  final _durations = <PreviewKind, List<int>>{};
  final _blocks = <String>{};
  @override
  final difficultyState = DifficultyState();
  @override
  int level(PreviewKind kind) => _levels[kind] ?? 0;
  @override
  void setLevel(ProgramActivity activity, int value) =>
      _levels[activity.kind] = value.clamp(0, activity.maxLevel);
  @override
  List<PracticeRecord> records(PreviewKind kind) =>
      List.unmodifiable(_records.values.where((r) => r.kind == kind));
  @override
  bool append(PracticeRecord record) {
    if (_records.containsKey(record.id)) return false;
    _records[record.id] = record;
    return true;
  }

  @override
  int exposures(PreviewKind kind) => _durations[kind]?.length ?? 0;
  @override
  int estimateSeconds(ProgramActivity a) {
    final values = _durations[a.kind];
    if (values == null || values.isEmpty) return a.estimatedSeconds;
    final sorted = values.toList()..sort();
    return sorted[sorted.length ~/ 2].clamp(45, 240);
  }

  @override
  void finishBlock(String id, ProgramActivity a, int seconds) {
    if (!_blocks.add(id)) return;
    (_durations[a.kind] ??= []).add(math.max(1, seconds));
  }
}

class DifficultyState {
  final since = <PreviewKind, int>{};
  final wins = <PreviewKind, int>{};
  final observed = <PreviewKind, List<PracticeRecord>>{};
}

class DifficultyController {
  DifficultyController(this.history, {this.policy = const ProgramPolicy()});
  final ProgramHistoryRepository history;
  final ProgramPolicy policy;
  Map<PreviewKind, int> get _since => history.difficultyState.since;
  Map<PreviewKind, int> get _wins => history.difficultyState.wins;
  Map<PreviewKind, List<PracticeRecord>> get _observed =>
      history.difficultyState.observed;
  void accept(ProgramActivity activity, PracticeRecord record) {
    if (!history.append(record)) return;
    final o = record.observation;
    // Only scored answers form the error-rate denominator. Keep all other
    // statuses in history without treating them as incorrect answers.
    if (o.practice ||
        o.status != PreviewResponseStatus.answered ||
        record.success == null) {
      return;
    }
    final evidence = _observed.putIfAbsent(activity.kind, () => []);
    if (o.level != history.level(activity.kind) ||
        evidence.any(
          (r) =>
              r.observation.contentId == o.contentId &&
              r.observation.level == o.level,
        )) {
      return;
    }
    evidence.add(record);
    final start = _since[activity.kind] ?? 0;
    final window = evidence.skip(start).toList();
    if (window.length < policy.window) return;
    if (activity.inhibition &&
        (window.where((r) => r.observation.target).length < policy.minimumGo ||
            window.where((r) => !r.observation.target).length <
                policy.minimumNoGo)) {
      return;
    }
    final go = window.where((r) => r.observation.target).toList();
    final noGo = window.where((r) => !r.observation.target).toList();
    double errorRate(List<PracticeRecord> rows) =>
        rows.where((r) => r.success == false).length / rows.length;
    final promotes = activity.inhibition
        ? errorRate(go) <= policy.promoteMaxErrorRate &&
              errorRate(noGo) <= policy.promoteMaxErrorRate
        : errorRate(window) <= policy.promoteMaxErrorRate;
    final lowers = activity.inhibition
        ? errorRate(go) >= policy.lowerMinErrorRate ||
              errorRate(noGo) >= policy.lowerMinErrorRate
        : errorRate(window) >= policy.lowerMinErrorRate;
    if (promotes &&
        window.every(
          (r) => r.observation.earlyResponses == 0 && !r.observation.usedHelp,
        )) {
      final wins = (_wins[activity.kind] ?? 0) + 1;
      _wins[activity.kind] = wins;
      if (wins >= policy.promoteWindows) {
        history.setLevel(activity, history.level(activity.kind) + 1);
        _wins[activity.kind] = 0;
      }
    } else {
      _wins[activity.kind] = 0;
      if (lowers) {
        history.setLevel(activity, history.level(activity.kind) - 1);
      }
    }
    _since[activity.kind] = evidence.length;
  }
}

class ProgramMemory {
  ProgramMemory(List<String> words, this.learnedAt, {this.level = 0})
    : words = List.unmodifiable(words);
  final List<String> words;
  final int learnedAt;
  final int level;
  int? recalledAt;
  final List<int> recallStarts = [];
  int? get actualDelayMs => recalledAt == null ? null : recalledAt! - learnedAt;
}
