import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../screening/domain/screening_plan.dart';
import 'quiz_preview_content.dart';
import 'quiz_preview_trials.dart';
import '../training_catalog.dart';

enum PreviewStage {
  ready,
  learning,
  gap,
  delay,
  rest,
  fixation,
  cue,
  response,
  feedback,
  completed,
  interrupted,
}

enum PreviewResponseStatus { answered, unknown, skipped, timedOut, interrupted }

class PreviewObservation {
  const PreviewObservation({
    required this.trial,
    required this.condition,
    required this.elapsedMs,
    this.correct,
    this.selected,
    this.responseMs,
    this.omission = false,
    this.commission = false,
    this.earlyResponses = 0,
    this.recalled,
    this.intrusions = 0,
    this.duplicates = 0,
    this.moves = 0,
    this.illegalMoves = 0,
    this.lureFalseAlarm = false,
    this.status = PreviewResponseStatus.answered,
    this.contentId = '',
    this.level = 0,
    this.practice = false,
    this.target = true,
    this.expectedRecall,
    this.usedHelp = false,
    this.selfChecked = false,
    this.retentionIntervalMs,
    this.studyConceptIds = const [],
    this.probeConceptId,
  });
  final int trial,
      elapsedMs,
      earlyResponses,
      intrusions,
      duplicates,
      moves,
      illegalMoves;
  final String condition;
  final bool? correct;
  final int? selected, responseMs, recalled;
  final bool omission, commission, lureFalseAlarm;
  final PreviewResponseStatus status;
  final String contentId;
  final int level;
  final bool practice, target;
  final int? expectedRecall;
  final bool usedHelp;
  final bool selfChecked;
  final int? retentionIntervalMs;
  final List<String> studyConceptIds;
  final String? probeConceptId;
}

class QuizPreviewController extends ChangeNotifier {
  QuizPreviewController(
    this.spec, {
    MonotonicClock? clock,
    Random? random,
    this.protocol = const PreviewProtocol(),
    List<PreviewTrial>? suppliedTrials,
    this.onObservation,
    this.nextTrial,
    this.onLearningCompleted,
    this.onResponsePresented,
    this.onLearningTrialCompleted,
  }) : clock = clock ?? StopwatchMonotonicClock(),
       random = random ?? Random() {
    trials = List.of(suppliedTrials ?? buildPreviewTrials(spec.kind, sample));
    if (trials.isEmpty) throw ArgumentError('Empty activity');
    _suppliedTrials = suppliedTrials == null ? null : List.of(suppliedTrials);
  }
  final QuizPreviewSpec spec;
  final MonotonicClock clock;
  final Random random;
  final PreviewProtocol protocol;
  late final List<PreviewTrial>? _suppliedTrials;
  final ValueChanged<PreviewObservation>? onObservation;
  final PreviewTrial Function(int)? nextTrial;
  final ValueChanged<List<String>>? onLearningCompleted;
  final VoidCallback? onResponsePresented;
  final ValueChanged<PreviewTrial>? onLearningTrialCompleted;
  late List<PreviewTrial> trials;
  PreviewStage stage = PreviewStage.ready;
  int sample = 0, index = 0, learningIndex = 0, revision = 0;
  int _phaseStart = 0, _trialStart = 0, _restMs = 1000;
  bool presented = false, targetHidden = false, _closed = false;
  bool peblGoNoGo = false;
  bool usedHelp = false;
  final List<int> taps = [];
  final Set<int> selectedCells = {};
  List<int> netTiles = [];
  int? _studyEndedAt, _responsePresentedAt;
  List<List<int>> pegs = [
    for (final p in towerInitial) [...p],
  ];
  int? selectedPeg;
  int moves = 0, illegalMoves = 0, earlyResponses = 0;
  String notice = '';
  final List<PreviewObservation> _observations = [];
  List<PreviewObservation> get observations => List.unmodifiable(_observations);
  PreviewTrial get trial => trials[index];
  bool get active => !{
    PreviewStage.ready,
    PreviewStage.feedback,
    PreviewStage.completed,
    PreviewStage.interrupted,
  }.contains(stage);
  bool get isLearning => stage == PreviewStage.learning;
  bool get timed => {
    PreviewKind.simpleReaction,
    PreviewKind.choiceReaction,
    PreviewKind.goNoGo,
    PreviewKind.heartsFlowers,
    PreviewKind.flanker,
    PreviewKind.stroop,
    PreviewKind.lexical,
    PreviewKind.digitSymbol,
    PreviewKind.continuousAttention,
    PreviewKind.vigilance,
    PreviewKind.spatialCue,
    PreviewKind.mentalRotation,
  }.contains(spec.kind);
  bool get hasDeadline =>
      timed &&
      (protocol.limitGeneralResponses ||
          {
            PreviewKind.goNoGo,
            PreviewKind.continuousAttention,
            PreviewKind.vigilance,
          }.contains(spec.kind));
  int get learningLength => trial.recallOnly
      ? 0
      : spec.kind == PreviewKind.corsi
      ? trial.sequence.length
      : spec.kind == PreviewKind.matrixRotation
      ? 1
      : trial.learning.length;
  List<int> get expectedSequence =>
      trial.reverse ? trial.sequence.reversed.toList() : trial.sequence;
  int get targetDuration => spec.kind == PreviewKind.continuousAttention
      ? protocol.attentionDisplayMs
      : protocol.responseMs;

  void _phase(PreviewStage value) {
    stage = value;
    presented = false;
    targetHidden = false;
    _phaseStart = clock.elapsedMs;
    revision++;
    notifyListeners();
  }

  /// Screen calls this after layout/paint. Stale frame callbacks cannot move the origin.
  void acknowledgeFrame(int expectedRevision) {
    if (_closed || expectedRevision != revision || presented || !active) return;
    presented = true;
    _phaseStart = clock.elapsedMs;
    if (stage == PreviewStage.response) {
      _responsePresentedAt = clock.elapsedMs;
      onResponsePresented?.call();
    }
  }

  void start() {
    if (_closed || stage != PreviewStage.ready) return;
    _begin();
  }

  void _begin() {
    _trialStart = clock.elapsedMs;
    learningIndex = 0;
    taps.clear();
    selectedCells.clear();
    netTiles = List.of(trial.tiles);
    if (!trial.recallOnly) _studyEndedAt = null;
    _responsePresentedAt = null;
    selectedPeg = null;
    pegs = [
      for (final p in trial.initialPegs) [...p],
    ];
    moves = 0;
    illegalMoves = 0;
    earlyResponses = 0;
    notice = '';
    usedHelp = false;
    _restMs = trial.foreperiodMs ?? 1000 + random.nextInt(1201);
    if (learningLength > 0) {
      _phase(PreviewStage.learning);
    } else if (spec.kind == PreviewKind.vigilance) {
      _phase(PreviewStage.rest);
    } else if (timed) {
      _phase(PreviewStage.fixation);
    } else {
      _phase(PreviewStage.response);
    }
  }

  void tick() {
    if (_closed || !active || !presented) return;
    final elapsed = clock.elapsedMs - _phaseStart;
    switch (stage) {
      case PreviewStage.learning:
        if (trial.manualLearning) return;
        if (spec.kind == PreviewKind.matrixRotation) return;
        if (elapsed >= protocol.learningMs) {
          if (learningIndex + 1 == learningLength) {
            _studyEndedAt = clock.elapsedMs;
            onLearningCompleted?.call(List.unmodifiable(trial.learning));
            onLearningTrialCompleted?.call(trial);
          }
          _phase(PreviewStage.gap);
        }
      case PreviewStage.gap:
        if (elapsed >= protocol.gapMs) {
          if (learningIndex + 1 < learningLength) {
            learningIndex++;
            _phase(PreviewStage.learning);
          } else {
            _phase(
              trial.learningOnly ? PreviewStage.completed : PreviewStage.delay,
            );
          }
        }
      case PreviewStage.delay:
        if (elapsed >= protocol.delayMs) _phase(PreviewStage.response);
      case PreviewStage.rest:
        if (elapsed >= _restMs) _phase(PreviewStage.fixation);
      case PreviewStage.fixation:
        if (elapsed >=
            (spec.kind == PreviewKind.simpleReaction
                ? _restMs
                : trial.foreperiodMs ?? protocol.fixationMs)) {
          _phase(
            spec.kind == PreviewKind.spatialCue
                ? PreviewStage.cue
                : PreviewStage.response,
          );
        }
      case PreviewStage.cue:
        if (elapsed >= protocol.cueMs) _phase(PreviewStage.response);
      case PreviewStage.response:
        if (hasDeadline && elapsed >= protocol.responseMs) {
          _record(
            correct: !trial.go,
            omission: trial.go,
            status: trial.go
                ? PreviewResponseStatus.timedOut
                : PreviewResponseStatus.answered,
          );
        } else if (spec.kind == PreviewKind.continuousAttention &&
            elapsed >= targetDuration &&
            !targetHidden) {
          targetHidden = true;
          notifyListeners();
        }
      default:
        break;
    }
  }

  void choose(int selected, {int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed || !active) return;
    if (stage != PreviewStage.response || !presented) {
      earlyResponses++;
      // 단순 반응: 원이 나오기 전에 누르면 틀린 것으로 끝낸다(2026-11-30 사용자 요청).
      if (spec.kind == PreviewKind.simpleReaction &&
          const {PreviewStage.rest, PreviewStage.fixation}.contains(stage)) {
        _record(correct: false, commission: true, early: true);
        return;
      }
      notice = '표적이 나온 뒤 반응하세요.';
      notifyListeners();
      return;
    }
    // Process an expired response window before accepting a late tap.
    if (hasDeadline && clock.elapsedMs - _phaseStart >= protocol.responseMs) {
      tick();
      return;
    }
    if (selected < 0 || selected >= trial.choices.length) return;
    _record(
      correct: trial.go && selected == trial.answer,
      selected: selected,
      commission: !trial.go,
      responseMs: clock.elapsedMs - _phaseStart,
      lureFalseAlarm: trial.criticalLure && selected != trial.answer,
    );
  }

  void completeStudy({int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed ||
        stage != PreviewStage.learning ||
        !presented ||
        !trial.manualLearning) {
      return;
    }
    if (learningIndex + 1 < learningLength) {
      learningIndex++;
      _phase(PreviewStage.learning);
      return;
    }
    _studyEndedAt = clock.elapsedMs;
    onLearningCompleted?.call(List.unmodifiable(trial.learning));
    onLearningTrialCompleted?.call(trial);
    _phase(PreviewStage.delay);
  }

  void revealName({int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed ||
        stage != PreviewStage.response ||
        !presented ||
        !trial.selfCheck) {
      return;
    }
    _record(responseMs: clock.elapsedMs - _phaseStart);
  }

  /// 그림 이름 떠올리기: 소리 내어 말한 이름을 적으면 정답과 맞춰 채점한다
  /// (2026-11-30 사용자 요청). 띄어쓰기·문장부호는 무시하고, 정답 이름이 들어
  /// 있으면 맞음('바나나예요'도 맞음).
  void answerName(String text, {int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    final answer = trial.answerText;
    if (_closed ||
        stage != PreviewStage.response ||
        !presented ||
        !trial.selfCheck ||
        answer == null) {
      return;
    }
    String norm(String v) => v.replaceAll(RegExp(r'[\s.,!?~·]'), '');
    final said = norm(text);
    if (said.isEmpty) return;
    _record(
      correct: said.contains(norm(answer)),
      responseMs: clock.elapsedMs - _phaseStart,
    );
  }

  void tapGrid(int cell, {int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed ||
        spec.kind != PreviewKind.gridCopy ||
        stage != PreviewStage.response ||
        !presented ||
        cell < 0 ||
        cell >= trial.matrixSize * trial.matrixSize) {
      return;
    }
    if (!selectedCells.add(cell)) selectedCells.remove(cell);
    notifyListeners();
  }

  void submitGrid({int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed ||
        spec.kind != PreviewKind.gridCopy ||
        stage != PreviewStage.response ||
        !presented) {
      return;
    }
    _record(
      correct: setEquals(selectedCells, trial.referenceCells.toSet()),
      responseMs: clock.elapsedMs - _phaseStart,
    );
  }

  void turnTile(int cell, {int? expectedRevision}) {
    if (expectedRevision != null && expectedRevision != revision) return;
    if (_closed ||
        spec.kind != PreviewKind.netPuzzle ||
        stage != PreviewStage.response ||
        !presented ||
        cell < 0 ||
        cell >= netTiles.length ||
        trial.fixedTiles.contains(cell)) {
      return;
    }
    netTiles[cell] = rotateNetTile(netTiles[cell]);
    moves++;
    if (validNet(netTiles, trial.matrixSize)) {
      _record(correct: true, responseMs: clock.elapsedMs - _phaseStart);
    } else {
      notifyListeners();
    }
  }

  void dismiss(PreviewResponseStatus status) {
    if (_closed ||
        !active ||
        status == PreviewResponseStatus.answered ||
        status == PreviewResponseStatus.timedOut ||
        status == PreviewResponseStatus.interrupted) {
      return;
    }
    // Skipping learning invalidates the block; it must never unlock recall.
    if (stage != PreviewStage.response || !presented) return;
    _record(status: status);
  }

  void help() {
    if (_closed || stage != PreviewStage.response) return;
    usedHelp = true;
    notice = spec.instruction;
    notifyListeners();
  }

  void refreshReadyTrial() {
    if (_closed || stage != PreviewStage.ready || nextTrial == null) return;
    trials[index] = nextTrial!(index);
  }

  void completePatternLearning() {
    if (_closed ||
        spec.kind != PreviewKind.matrixRotation ||
        stage != PreviewStage.learning ||
        !presented) {
      return;
    }
    _phase(PreviewStage.delay);
  }

  void recall(String text) {
    if (_closed || stage != PreviewStage.response || !presented) return;
    if (spec.kind != PreviewKind.freeRecall &&
        spec.kind != PreviewKind.pairedRecall) {
      return;
    }
    final tokens = text
        .trim()
        .split(RegExp(r'[\s,，]+'))
        .where((s) => s.isNotEmpty)
        .map(TrainingCatalog.canonicalize)
        .toList();
    final unique = tokens.toSet();
    if (spec.kind == PreviewKind.freeRecall) {
      _record(
        recalled: trial.learning.where(unique.contains).length,
        responseMs: clock.elapsedMs - _phaseStart,
        duplicates: tokens.length - unique.length,
        intrusions: unique.where((s) => !trial.learning.contains(s)).length,
      );
    } else {
      _record(
        correct: TrainingCatalog.canonicalize(text) == trial.answerText,
        responseMs: clock.elapsedMs - _phaseStart,
      );
    }
    // Only counts/correctness are retained, never the entered string.
  }

  void tapPosition(int position) {
    if (_closed ||
        spec.kind != PreviewKind.corsi ||
        stage != PreviewStage.response ||
        !presented) {
      return;
    }
    if (position < 0 || position >= 9) return;
    taps.add(position);
    if (taps.length == expectedSequence.length) {
      _record(
        correct: listEquals(taps, expectedSequence),
        responseMs: clock.elapsedMs - _phaseStart,
      );
    } else {
      notifyListeners();
    }
  }

  void tapPeg(int peg) {
    if (_closed ||
        spec.kind != PreviewKind.tower ||
        stage != PreviewStage.response ||
        !presented) {
      return;
    }
    if (peg < 0 || peg >= pegs.length) return;
    if (selectedPeg == null) {
      if (pegs[peg].isNotEmpty) selectedPeg = peg;
    } else if (selectedPeg == peg) {
      selectedPeg = null;
    } else if (pegs[peg].length >= towerCapacities[peg]) {
      illegalMoves++;
      notice = '기둥이 가득 찼어요.\n다른 기둥을 고르세요.';
    } else {
      pegs[peg].add(pegs[selectedPeg!].removeLast());
      selectedPeg = null;
      moves++;
      notice = '';
      if (List.generate(
        3,
        (i) => listEquals(pegs[i], trial.goal[i]),
      ).every((v) => v)) {
        _record(correct: true, responseMs: clock.elapsedMs - _phaseStart);
        return;
      }
    }
    notifyListeners();
  }

  void _record({
    bool? correct,
    int? selected,
    int? responseMs,
    int? recalled,
    int duplicates = 0,
    int intrusions = 0,
    bool omission = false,
    bool commission = false,
    bool lureFalseAlarm = false,
    PreviewResponseStatus status = PreviewResponseStatus.answered,
    bool early = false,
  }) {
    if (stage != PreviewStage.response && !early) return;
    _observations.add(
      PreviewObservation(
        trial: index + 1,
        condition: trial.condition,
        elapsedMs: clock.elapsedMs - _trialStart,
        correct: correct,
        selected: selected,
        responseMs: responseMs,
        recalled: recalled,
        duplicates: duplicates,
        intrusions: intrusions,
        omission: omission,
        commission: commission,
        earlyResponses: earlyResponses,
        moves: moves,
        illegalMoves: illegalMoves,
        lureFalseAlarm: lureFalseAlarm,
        status: status,
        contentId: trial.id,
        level: trial.level,
        practice: trial.practice,
        target: trial.go,
        expectedRecall: spec.kind == PreviewKind.freeRecall
            ? trial.learning.length
            : null,
        usedHelp: usedHelp,
        selfChecked: trial.selfCheck,
        studyConceptIds: List.unmodifiable(trial.studyConceptIds),
        probeConceptId: trial.probeConceptId,
        retentionIntervalMs:
            _studyEndedAt != null && _responsePresentedAt != null
            ? _responsePresentedAt! - _studyEndedAt!
            : null,
      ),
    );
    onObservation?.call(_observations.last);
    _phase(PreviewStage.feedback);
  }

  void next() {
    if (_closed || stage != PreviewStage.feedback) return;
    if (index + 1 == trials.length) {
      _phase(PreviewStage.completed);
    } else {
      final wasPractice = trial.practice;
      index++;
      if (nextTrial != null) trials[index] = nextTrial!(index);
      if (wasPractice && !trial.practice) {
        _phase(PreviewStage.ready);
        return;
      }
      if (spec.kind == PreviewKind.goNoGo && peblGoNoGo && index == 4) {
        _phase(PreviewStage.ready);
      } else {
        _begin();
      }
    }
  }

  void setGoNoGoProtocol(bool pebl) {
    if (stage != PreviewStage.ready || index != 0) return;
    peblGoNoGo = pebl;
    trials = buildPreviewTrials(spec.kind, sample, peblGoNoGo: pebl);
    notifyListeners();
  }

  void reset({bool next = false}) {
    if (_closed) return;
    if (next) sample++;
    index = 0;
    learningIndex = 0;
    taps.clear();
    selectedPeg = null;
    pegs = [
      for (final p in towerInitial) [...p],
    ];
    _observations.clear();
    moves = 0;
    illegalMoves = 0;
    earlyResponses = 0;
    notice = '';
    trials = List.of(
      _suppliedTrials ??
          buildPreviewTrials(spec.kind, sample, peblGoNoGo: peblGoNoGo),
    );
    _phase(PreviewStage.ready);
  }

  void interrupt() {
    if (_closed || (!active && stage != PreviewStage.feedback)) return;
    if (active) {
      final record = PreviewObservation(
        trial: index + 1,
        condition: trial.condition,
        elapsedMs: clock.elapsedMs - _trialStart,
        status: PreviewResponseStatus.interrupted,
        contentId: trial.id,
        level: trial.level,
        practice: trial.practice,
        target: trial.go,
      );
      _observations.add(record);
      onObservation?.call(record);
    }
    selectedPeg = null;
    taps.clear();
    notice = '';
    _phase(PreviewStage.interrupted);
  }

  @override
  void dispose() {
    _closed = true;
    revision++;
    super.dispose();
  }
}
