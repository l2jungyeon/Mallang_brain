import 'package:flutter/foundation.dart';

import '../screening/domain/models.dart';
import '../screening/domain/screening_plan.dart';
import 'program_content.dart';
import 'program_repository.dart';

class ProgramJourneyPlan {
  ProgramJourneyPlan(List<ActivityItem> items, {this.analysisId})
    : items = List.unmodifiable(items) {
    if (items.isEmpty ||
        items.map((i) => i.id).toSet().length != items.length ||
        items.any(
          (i) =>
              !domainIds.contains(i.domain) ||
              (i.kind == ActivityKind.choice &&
                  (i.choices.isEmpty ||
                      i.answer < 0 ||
                      i.answer >= i.choices.length)),
        )) {
      throw ArgumentError('Unsupported activity content');
    }
  }
  final List<ActivityItem> items;
  final String? analysisId;

  factory ProgramJourneyPlan.compose(
    List<ProgramSummary> catalogue,
    ScreeningResult? result,
  ) {
    final available = catalogue.expand((p) => p.domains).toSet();
    final priority = <String>{...?result?.ruleFocusDomains};
    for (final recommendation
        in result?.recommendations ?? <ProgramRecommendation>[]) {
      // A server recommendation must reference an available catalogue item.
      for (final p in catalogue.where(
        (p) => p.id == recommendation.programId,
      )) {
        priority.addAll(p.domains.where(recommendation.domainIds.contains));
      }
    }
    for (final d in result?.domains ?? <DomainResult>[]) {
      if (d.status == DomainStatus.evaluated &&
          d.level == 'demo_practice_suggested') {
        priority.add(d.id);
      }
    }
    final supported = activityItems
        .where((i) => available.contains(i.domain))
        .toList();
    return ProgramJourneyPlan([
      for (final domain in priority)
        ...supported.where((i) => i.domain == domain),
      ...supported.where((i) => !priority.contains(i.domain)),
    ], analysisId: result?.analysisId);
  }
}

enum JourneyStage { ready, active, feedback, completed, interrupted }

enum MemoryPhase { learning, recall }

enum ReactionPhase { ready, waiting, signal }

class ActivityResponse {
  const ActivityResponse({
    required this.itemId,
    required this.elapsedMs,
    this.selectedIndex,
    this.correct,
    this.recalledCount,
    this.reactionMs,
    this.timedOut = false,
    this.earlyTaps = 0,
  });
  final String itemId;
  final int elapsedMs;
  final int? selectedIndex, recalledCount, reactionMs;
  final bool? correct;
  final bool timedOut;
  final int earlyTaps;
}

class ProgramJourneyController extends ChangeNotifier {
  ProgramJourneyController(this.plan, {MonotonicClock? clock})
    : clock = clock ?? StopwatchMonotonicClock();
  final ProgramJourneyPlan plan;
  final MonotonicClock clock;
  static int _serial = 0;
  String? attemptId;
  JourneyStage stage = JourneyStage.ready;
  MemoryPhase memoryPhase = MemoryPhase.learning;
  ReactionPhase reactionPhase = ReactionPhase.ready;
  int index = 0, _startedMs = 0, _signalMs = 0, earlyTaps = 0;
  final List<ActivityResponse> _responses = [];
  List<ActivityResponse> get responses => List.unmodifiable(_responses);
  ActivityItem get current => plan.items[index];
  double get progress => _responses.length / plan.items.length;

  void start() {
    if (stage == JourneyStage.active || stage == JourneyStage.feedback) return;
    attemptId =
        'activity_${DateTime.now().microsecondsSinceEpoch}_${_serial++}';
    _responses.clear();
    index = 0;
    _begin();
    notifyListeners();
  }

  void _begin() {
    stage = JourneyStage.active;
    _startedMs = clock.elapsedMs;
    memoryPhase = MemoryPhase.learning;
    reactionPhase = ReactionPhase.ready;
    earlyTaps = 0;
  }

  bool _accept(String id, ActivityKind kind) =>
      stage == JourneyStage.active && current.id == id && current.kind == kind;

  void choose(String id, int selected) {
    if (!_accept(id, ActivityKind.choice) ||
        selected < 0 ||
        selected >= current.choices.length) {
      return;
    }
    _record(
      ActivityResponse(
        itemId: id,
        elapsedMs: clock.elapsedMs - _startedMs,
        selectedIndex: selected,
        correct: selected == current.answer,
      ),
    );
  }

  void beginRecall(String id) {
    if (!_accept(id, ActivityKind.memory) ||
        memoryPhase != MemoryPhase.learning) {
      return;
    }
    memoryPhase = MemoryPhase.recall;
    _startedMs = clock.elapsedMs;
    notifyListeners();
  }

  void recall(String id, String text) {
    if (!_accept(id, ActivityKind.memory) ||
        memoryPhase != MemoryPhase.recall) {
      return;
    }
    final tokens = text
        .split(RegExp(r'[\s,，]+'))
        .where((w) => w.isNotEmpty)
        .toSet();
    // Retain counts only; no transcript or typed raw text is logged or persisted.
    _record(
      ActivityResponse(
        itemId: id,
        elapsedMs: clock.elapsedMs - _startedMs,
        recalledCount: activityMemoryWords.where(tokens.contains).length,
      ),
    );
  }

  void startReaction(String id) {
    if (!_accept(id, ActivityKind.reaction) ||
        reactionPhase != ReactionPhase.ready) {
      return;
    }
    reactionPhase = ReactionPhase.waiting;
    // Explicit demo timing, unrelated to screening/clinical thresholds.
    _signalMs = clock.elapsedMs + 1500;
    notifyListeners();
  }

  void tick() {
    if (stage != JourneyStage.active ||
        current.kind != ActivityKind.reaction ||
        reactionPhase == ReactionPhase.ready) {
      return;
    }
    final now = clock.elapsedMs;
    if (reactionPhase == ReactionPhase.waiting && now >= _signalMs) {
      reactionPhase = ReactionPhase.signal;
      _signalMs =
          now; // Time from actual UI signal, not a delayed timer deadline.
      notifyListeners();
    } else if (reactionPhase == ReactionPhase.signal &&
        now - _signalMs >= 10000) {
      _record(
        ActivityResponse(
          itemId: current.id,
          elapsedMs: now - _startedMs,
          timedOut: true,
          earlyTaps: earlyTaps,
        ),
      );
    }
  }

  void react(String id) {
    if (!_accept(id, ActivityKind.reaction) ||
        reactionPhase == ReactionPhase.ready) {
      return;
    }
    if (reactionPhase == ReactionPhase.waiting) {
      earlyTaps++;
      reactionPhase = ReactionPhase.ready;
      notifyListeners();
      return;
    }
    final now = clock.elapsedMs;
    _record(
      ActivityResponse(
        itemId: id,
        elapsedMs: now - _startedMs,
        reactionMs: now - _signalMs >= 10000 ? null : now - _signalMs,
        timedOut: now - _signalMs >= 10000,
        earlyTaps: earlyTaps,
      ),
    );
  }

  void _record(ActivityResponse response) {
    _responses.add(response);
    stage = JourneyStage.feedback;
    notifyListeners();
  }

  void next(String expectedId) {
    if (stage != JourneyStage.feedback || current.id != expectedId) return;
    if (index == plan.items.length - 1) {
      stage = JourneyStage.completed;
    } else {
      index++;
      _begin();
    }
    notifyListeners();
  }

  void interrupt() {
    if (stage != JourneyStage.active && stage != JourneyStage.feedback) return;
    stage = JourneyStage.interrupted;
    notifyListeners();
  }
}
