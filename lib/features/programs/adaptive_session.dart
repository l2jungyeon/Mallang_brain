import 'package:flutter/foundation.dart';

import '../screening/domain/screening_plan.dart';
import 'adaptive_content.dart';
import 'adaptive_program.dart';
import 'preview/quiz_preview_content.dart';
import 'preview/quiz_preview_controller.dart';
import 'preview/quiz_preview_trials.dart';

class AdaptiveProgramSession extends ChangeNotifier {
  AdaptiveProgramSession(
    this.plan,
    this.history, {
    this.content = const LocalProgramContentRepository(),
    MonotonicClock? clock,
    ProgramPolicy policy = const ProgramPolicy(),
  }) : clock = clock ?? StopwatchMonotonicClock(),
       difficulty = DifficultyController(history, policy: policy),
       id = 'practice_${++_serial}' {
    for (final b in plan.blocks) {
      initialLevels[b.activity.kind] = history.level(b.activity.kind);
    }
    _prepare();
  }
  static int _serial = 0;
  final String id;
  final AdaptiveProgramPlan plan;
  final ProgramHistoryRepository history;
  final ProgramContentRepository content;
  final MonotonicClock clock;
  final DifficultyController difficulty;
  final Map<PreviewKind, int> initialLevels = {};
  final List<PracticeRecord> records = [];
  final Map<String, ProgramMemory> memories = {};
  final Set<String> completedBlocks = {};
  final Map<String, int> _learningSeconds = {};
  int index = 0, attempt = 0, _blockStart = 0, _blockLevel = 0;
  bool _closed = false;
  List<String>? _recognitionStudy;
  late List<PreviewTrial> trials;
  bool get completed => index == plan.blocks.length;
  ProgramBlock get block => plan.blocks[index];
  bool get frozenLevel =>
      block.activity.deferredMemory ||
      block.activity.kind == PreviewKind.recognition;
  void _prepare() {
    final b = block;
    if (b.requires != null &&
        (!completedBlocks.contains(b.requires) ||
            !memories.containsKey(b.memoryKey))) {
      throw StateError('Learning required');
    }
    _blockStart = clock.elapsedMs;
    _recognitionStudy = null;
    _blockLevel = b.phase == ProgramBlockPhase.recall
        ? memories[b.memoryKey]!.level
        : history.level(b.activity.kind);
    trials = List.generate(
      b.phase == ProgramBlockPhase.activity ? b.effectiveTrials : 1,
      makeTrial,
    );
  }

  PreviewTrial makeTrial(int trialIndex) {
    final b = block;
    final seed =
        int.parse(id.substring('practice_'.length)) * 10000 +
        index * 100 +
        trialIndex +
        attempt * 1000;
    final level = frozenLevel ? _blockLevel : history.level(b.activity.kind);
    var t = content.create(
      b.activity,
      level,
      seed,
      phase: b.phase,
      learnedWords: b.activity.kind == PreviewKind.recognition && trialIndex > 0
          ? _recognitionStudy
          : b.phase == ProgramBlockPhase.recall
          ? memories[b.memoryKey]?.words
          : null,
    );
    if (b.activity.kind == PreviewKind.recognition && trialIndex == 0) {
      _recognitionStudy = List.of(t.learning);
    }
    if (b.activity.kind == PreviewKind.recognition && trialIndex > 0) {
      t = stampTrial(
        t,
        id: t.id,
        level: t.level,
        practice: false,
        recallOnly: true,
      );
    }
    return t;
  }

  void learned(List<String> words) {
    if (_closed || block.phase != ProgramBlockPhase.learning || words.isEmpty) {
      return;
    }
    memories[block.memoryKey!] = ProgramMemory(
      words,
      clock.elapsedMs,
      level: _blockLevel,
    );
  }

  void learnedTrial(PreviewTrial trial) {
    if (_closed || trial.practice) return;
    learned(trial.learning);
  }

  void responsePresented() {
    if (_closed || block.phase != ProgramBlockPhase.recall) return;
    final memory = memories[block.memoryKey];
    if (memory == null) throw StateError('Learning required');
    if (memory.recalledAt == null) {
      memory.recalledAt = clock.elapsedMs;
      memory.recallStarts.add(clock.elapsedMs);
    }
  }

  void observe(PreviewObservation observation) {
    if (_closed || completed) return;
    final record = PracticeRecord(
      id: '$id:${block.id}:$attempt:${observation.trial}',
      sessionId: id,
      blockId: block.id,
      kind: block.activity.kind,
      observation: observation,
    );
    if (records.any((r) => r.id == record.id)) return;
    records.add(record);
    difficulty.accept(block.activity, record);
  }

  void finishBlock() {
    if (_closed || completed) return;
    final b = block;
    if (b.phase == ProgramBlockPhase.learning &&
        memories[b.memoryKey] == null) {
      throw StateError('Learning did not complete');
    }
    completedBlocks.add(b.id);
    final seconds = (clock.elapsedMs - _blockStart) ~/ 1000;
    if (b.phase == ProgramBlockPhase.learning) {
      _learningSeconds[b.memoryKey!] = seconds;
    }
    // Learning + recall is one exposure; the between-task delay is not its duration.
    if (b.phase != ProgramBlockPhase.learning) {
      history.finishBlock(
        '$id:${b.id}',
        b.activity,
        b.phase == ProgramBlockPhase.recall
            ? seconds + (_learningSeconds[b.memoryKey] ?? 0)
            : (30 +
                      (seconds - 30).clamp(0, 86400) *
                          b.activity.trials /
                          b.effectiveTrials)
                  .ceil(),
      );
    }
    index++;
    attempt = 0;
    if (!completed) _prepare();
    notifyListeners();
  }

  void restartBlock() {
    if (_closed || completed) return;
    attempt++;
    if (block.phase == ProgramBlockPhase.recall) {
      memories[block.memoryKey]!.recalledAt = null;
    }
    if (block.phase == ProgramBlockPhase.learning) {
      memories.remove(block.memoryKey);
    }
    _prepare();
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
