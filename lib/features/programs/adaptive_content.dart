import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'adaptive_program.dart';
import 'program_content.dart';
import 'preview/quiz_preview_content.dart';
import 'preview/quiz_preview_trials.dart';
import 'korean_content_bank.dart';
import 'training_catalog.dart';

/// Boundary for a reviewed fixed bank or seeded generator supplied later.
abstract class ProgramContentRepository {
  List<ProgramActivity> get supported;
  PreviewTrial create(
    ProgramActivity activity,
    int level,
    int seed, {
    bool practice = false,
    ProgramBlockPhase phase = ProgramBlockPhase.activity,
    List<String>? learnedWords,
  });
}

class LocalProgramContentRepository implements ProgramContentRepository {
  const LocalProgramContentRepository();
  @override
  List<ProgramActivity> get supported => programActivities;
  @override
  PreviewTrial create(
    ProgramActivity a,
    int requestedLevel,
    int seed, {
    bool practice = false,
    ProgramBlockPhase phase = ProgramBlockPhase.activity,
    List<String>? learnedWords,
  }) {
    if (!supported.any((s) => s.kind == a.kind)) {
      throw StateError('Unsupported activity');
    }
    final level = requestedLevel.clamp(0, a.maxLevel);
    final random = Random(seed);
    final curated = TrainingCatalog.create(
      a.kind,
      level,
      seed,
      learningOnly: phase == ProgramBlockPhase.learning,
      recallOnly: phase == ProgramBlockPhase.recall,
      learnedWords: learnedWords,
    );
    if (curated != null) {
      return stampTrial(
        curated,
        id: curated.id,
        level: level,
        practice: practice,
      );
    }
    final base = buildPreviewTrials(a.kind, seed);
    var t = base[seed % base.length];
    switch (a.kind) {
      case PreviewKind.pictureNaming:
      case PreviewKind.pictureChoice:
      case PreviewKind.sentenceRoles:
      case PreviewKind.categoryChoice:
      case PreviewKind.storyRecall:
      case PreviewKind.gridCopy:
      case PreviewKind.netPuzzle:
      case PreviewKind.ruleSwitch:
      case PreviewKind.visualSearch:
        throw StateError('Missing curated activity content');
      case PreviewKind.mentalRotation:
        t = PreviewTrial(
          condition: '회전과 거울상',
          choices: const ['같은 모양', '다른 모양'],
          angle: [0, 90, 135][level],
          mirror: seed.isOdd,
          answer: seed.isOdd ? 1 : 0,
        );
      case PreviewKind.matrixRotation:
        final size = level + 2;
        final positions = List.generate(size * size, (i) => i)..shuffle(random);
        final reference = positions.take(level + 1).toList()..sort();
        final rotated = [
          for (final i in reference) (i % size) * size + size - 1 - i ~/ size,
        ]..sort();
        final matches = seed.isEven;
        final changed = List<int>.of(rotated);
        if (!matches) {
          changed[0] = List.generate(
            size * size,
            (i) => i,
          ).firstWhere((i) => !rotated.contains(i));
        }
        t = PreviewTrial(
          condition: '90도 회전 비교',
          referenceCells: reference,
          cells: changed,
          matrixSize: size,
          choices: const ['같은 모양', '다른 모양'],
          answer: matches ? 0 : 1,
        );
      case PreviewKind.corsi:
        final sequence = List.generate(9, (i) => i)..shuffle(random);
        final reverse = level == 2;
        t = PreviewTrial(
          condition: reverse ? '본 순서의 반대로 누르세요' : '본 순서대로 누르세요',
          sequence: sequence.take(level == 0 ? 1 : 2).toList(),
          reverse: reverse,
        );
      case PreviewKind.tower:
        final goals = towerGoals(level + 1);
        t = PreviewTrial(
          condition: '${level + 1}번 이동 계획',
          goal: goals[seed % goals.length],
        );
      case PreviewKind.stroop:
        final conflict = seed % 4 < level + 1;
        final blue = seed.isEven;
        t = PreviewTrial(
          condition: conflict ? '색과 뜻이 달라요' : '색과 뜻이 같아요',
          text: blue != conflict ? '파랑' : '빨강',
          color: blue ? 0xff245fbd : 0xffc13030,
          choices: const ['빨강', '파랑'],
          answer: blue ? 1 : 0,
        );
      case PreviewKind.goNoGo:
        // Balanced evidence in each small block. Position changes add interference.
        final go = seed.isEven;
        t = PreviewTrial(
          condition: '원에 반응 · 팔각형에는 멈춤',
          text: go ? 'circle' : 'stop',
          side: level == 0 ? 0 : seed % (level + 1),
          choices: const ['반응'],
          go: go,
          answer: 0,
        );
      case PreviewKind.heartsFlowers:
        final flower = seed % 4 < level + 1;
        final side = seed % 2;
        t = PreviewTrial(
          condition: flower ? '꽃: 반대쪽' : '하트: 같은 쪽',
          text: flower ? 'flower' : 'heart',
          side: side,
          choices: const ['왼쪽', '오른쪽'],
          answer: flower ? 1 - side : side,
        );
      case PreviewKind.flanker:
        final conflict = seed % 4 < level + 1;
        final side = seed % 2;
        t = PreviewTrial(
          condition: conflict ? '불일치' : '일치',
          text:
              '${side == 0 ? 'left' : 'right'}_${conflict ? 'conflict' : 'same'}',
          choices: const ['왼쪽', '오른쪽'],
          answer: side,
        );
      case PreviewKind.analogy:
      case PreviewKind.trivia:
        final fixed = legacyChoiceTrials(a.kind);
        t = fixed[seed % fixed.length];
        if (level == 0) t = reduceChoices(t, 2);
      case PreviewKind.lexical:
        final pool = koreanLexicalPairs;
        final i = seed % pool.length;
        t = PreviewTrial(
          condition: '단어 찾기',
          text: pool[i].word,
          choices: const ['단어', '비단어'],
          answer: pool[i].isWord ? 0 : 1,
        );
      case PreviewKind.freeRecall:
        if (phase == ProgramBlockPhase.recall &&
            (learnedWords == null || learnedWords.isEmpty)) {
          throw StateError('Learning required before recall');
        }
        final words = phase == ProgramBlockPhase.recall
            ? learnedWords!
            : (List<String>.of(
                koreanRecallWords,
              )..shuffle(random)).take(freeRecallWordCounts[level]).toList();
        t = PreviewTrial(
          condition: phase == ProgramBlockPhase.learning
              ? '단어를 기억해 두세요'
              : '기억한 단어를 입력하세요',
          learning: words,
          learningOnly: phase == ProgramBlockPhase.learning,
          recallOnly: phase == ProgramBlockPhase.recall,
        );
      case PreviewKind.pairedRecall:
        const pairs = koreanMemoryPairs;
        final start = seed % pairs.length;
        final selected = List.generate(
          level + 1,
          (i) => pairs[(start + i) % pairs.length],
        );
        final probe = selected[seed % selected.length];
        t = PreviewTrial(
          condition: '단어 짝 기억',
          learning: [for (final p in selected) '${p.$1} — ${p.$2}'],
          text: '${probe.$1}와 짝을 이룬 단어는?',
          answerText: probe.$2,
        );
      case PreviewKind.recognition:
        throw StateError('Curated Korean recognition data unavailable');
      case PreviewKind.simpleReaction:
        t = const PreviewTrial(
          condition: '원이 나오면 반응',
          text: 'circle',
          choices: ['반응'],
          answer: 0,
        );
      case PreviewKind.choiceReaction:
        final choices = level == 0 ? ['A', 'D'] : ['A', 'D', 'F'];
        final i = seed % choices.length;
        t = PreviewTrial(
          condition: '같은 글자 찾기',
          text: choices[i],
          choices: choices,
          answer: i,
        );
      case PreviewKind.digitSymbol:
        final choices = const [
          '○',
          '△',
          '□',
          '◇',
          '＋',
          '×',
          '＝',
          '∩',
          '∪',
        ].take(level + 2).toList();
        final i = seed % choices.length;
        t = PreviewTrial(
          condition: '대응표를 보며 찾기',
          text: '${i + 1}',
          choices: choices,
          answer: i,
        );
      case PreviewKind.continuousAttention:
        final go = seed.isEven;
        final letters = ['A', 'B', 'C'].take(level + 1).toList();
        t = PreviewTrial(
          condition: 'X에는 멈춤 · 그 외 반응',
          text: go ? letters[seed % letters.length] : 'X',
          choices: const ['반응'],
          go: go,
          answer: 0,
        );
      case PreviewKind.vigilance:
        final go = seed.isEven;
        t = PreviewTrial(
          condition: 'X에만 반응',
          text: go ? 'X' : ['O', 'K', 'Y'][level],
          choices: const ['반응'],
          go: go,
          answer: 0,
        );
      case PreviewKind.spatialCue:
        final side = seed % 2;
        final invalid = seed % 4 < level;
        t = PreviewTrial(
          condition: invalid ? '반대쪽 단서' : '같은 쪽 단서',
          text: 'X',
          side: side,
          cueSide: invalid ? 1 - side : side,
          choices: const ['왼쪽', '오른쪽'],
          answer: side,
        );
    }
    // The content signature excludes session/seed: repeated identical items cannot
    // masquerade as independent evidence for automatic promotion.
    final variant = a.kind == PreviewKind.mentalRotation ? seed % 16 : 0;
    final temporal = {
      PreviewKind.goNoGo,
      PreviewKind.heartsFlowers,
      PreviewKind.stroop,
      PreviewKind.flanker,
      PreviewKind.simpleReaction,
      PreviewKind.choiceReaction,
      PreviewKind.digitSymbol,
      PreviewKind.continuousAttention,
      PreviewKind.vigilance,
      PreviewKind.spatialCue,
    }.contains(a.kind);
    final foreperiod = temporal ? 1000 + random.nextInt(1501) : null;
    final signature = jsonEncode([
      a.id,
      level,
      t.text,
      t.choices,
      t.answer,
      t.learning,
      t.sequence,
      t.cells,
      t.referenceCells,
      t.angle,
      t.mirror,
      t.color,
      t.goal,
      t.side,
      t.cueSide,
      t.reverse,
      variant,
      foreperiod,
    ]);
    var hash = 2166136261;
    for (final unit in signature.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0xffffffff;
    }
    return stampTrial(
      t,
      id: '${a.id}:$level:${hash.toRadixString(16)}',
      level: level,
      practice: practice,
      variant: variant,
      foreperiodMs: foreperiod,
    );
  }
}

PreviewTrial stampTrial(
  PreviewTrial t, {
  required String id,
  required int level,
  bool practice = false,
  bool? recallOnly,
  List<String>? learning,
  int? variant,
  int? foreperiodMs,
}) => PreviewTrial(
  id: id,
  level: level,
  practice: practice,
  condition: t.condition,
  text: t.text,
  choices: t.choices,
  answer: t.answer,
  go: t.go,
  side: t.side,
  cueSide: t.cueSide,
  learning: learning ?? t.learning,
  sequence: t.sequence,
  cells: t.cells,
  referenceCells: t.referenceCells,
  angle: t.angle,
  mirror: t.mirror,
  color: t.color,
  answerText: t.answerText,
  criticalLure: t.criticalLure,
  goal: t.goal,
  reverse: t.reverse,
  matrixSize: t.matrixSize,
  initialPegs: t.initialPegs,
  learningOnly: t.learningOnly,
  recallOnly: recallOnly ?? t.recallOnly,
  variant: variant ?? t.variant,
  foreperiodMs: foreperiodMs ?? t.foreperiodMs,
  imageAsset: t.imageAsset,
  selfCheck: t.selfCheck,
  manualLearning: t.manualLearning,
  tiles: t.tiles,
  fixedTiles: t.fixedTiles,
  studyConceptIds: t.studyConceptIds,
  probeConceptId: t.probeConceptId,
);

PreviewTrial reduceChoices(PreviewTrial t, int count) {
  final indices = <int>[
    t.answer!,
    ...List.generate(t.choices.length, (i) => i).where((i) => i != t.answer),
  ].take(count).toList()..sort();
  return PreviewTrial(
    condition: t.condition,
    text: t.text,
    choices: indices.map((i) => t.choices[i]).toList(),
    answer: indices.indexOf(t.answer!),
  );
}

/// Adapt existing reviewed Korean questions into the common execution contract.
List<PreviewTrial> legacyChoiceTrials(PreviewKind kind) {
  final prefix = kind == PreviewKind.analogy ? 'analogy_' : 'knowledge_';
  final fromLegacy = activityItems
      .where((i) => i.id.startsWith(prefix))
      .map(
        (i) => PreviewTrial(
          condition: '한국어 생활 문항',
          text: i.prompt,
          choices: i.choices,
          answer: i.answer,
        ),
      )
      .toList();
  final bankKind = kind == PreviewKind.analogy ? 'analogy' : 'trivia';
  final fromBank = koreanItemsOf(bankKind).map(
    (item) => PreviewTrial(
      id: item.id,
      condition: '한국어 ${kind == PreviewKind.analogy ? '관계 유추' : '생활 문항'}',
      text: item.prompt,
      choices: item.choices,
      answer: item.answer,
    ),
  );
  return [...fromLegacy, ...fromBank];
}

/// Breadth-first legal-move search establishes the actual minimum distance.
List<List<List<int>>> towerGoals(int distance) {
  final queue = Queue<(List<List<int>>, int)>()..add((towerInitial, 0));
  final seen = <String>{};
  final result = <List<List<int>>>[];
  while (queue.isNotEmpty) {
    final (state, depth) = queue.removeFirst();
    if (!seen.add(jsonEncode(state))) continue;
    if (depth == distance) {
      result.add(state);
      continue;
    }
    for (var from = 0; from < 3; from++) {
      if (state[from].isEmpty) continue;
      for (var to = 0; to < 3; to++) {
        if (from == to || state[to].length >= towerCapacities[to]) continue;
        final next = [
          for (final p in state) [...p],
        ];
        next[to].add(next[from].removeLast());
        queue.add((next, depth + 1));
      }
    }
  }
  if (result.isEmpty) throw StateError('Unreachable tower level');
  return result;
}
