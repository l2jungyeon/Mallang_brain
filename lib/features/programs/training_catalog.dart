import 'dart:convert';
import 'dart:math';

import 'preview/quiz_preview_content.dart';
import 'preview/quiz_preview_trials.dart';
import 'training_catalog.g.dart';

/// 단어 자유 회상에서 기억할 단어 수(난이도 하·중·상). 예전 1·2·3개는 너무 적었다
/// (2026-11-30 사용자 요청). 묶음 하나가 5단어라 이웃 묶음까지 이어 쓴다(모두 다른 단어).
const freeRecallWordCounts = [4, 6, 8];

/// 보면서 모양 채우기의 (격자 한 변, 채울 칸 수)(난이도 하·중·상). 칸들이 이어진 모양으로
/// 만든다(2026-11-30 사용자 요청: 1~3칸 점은 너무 쉬웠다). 어르신이 누르기 쉽게 4×4 까지만.
const gridCopyShapes = [(3, 4), (4, 6), (4, 8)];

/// [size]×[size] 격자 안에서 [count]칸이 위아래·옆으로 이어진 모양(같은 seed → 같은 모양).
List<int> connectedShape(int size, int count, Random random) {
  final cells = {random.nextInt(size * size)};
  while (cells.length < count) {
    final edge = <int>[
      for (final c in cells)
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
          if (c % size + dx >= 0 &&
              c % size + dx < size &&
              c ~/ size + dy >= 0 &&
              c ~/ size + dy < size &&
              !cells.contains(c + dx + dy * size))
            c + dx + dy * size,
    ];
    cells.add(edge[random.nextInt(edge.length)]);
  }
  return cells.toList()..sort();
}

/// Preprocessed local content. This boundary never downloads or translates data.
class TrainingCatalog {
  static final Map<String, dynamic> _aliases =
      jsonDecode(trainingAliasesJson) as Map<String, dynamic>;
  static String canonicalize(String word) =>
      _aliases[word.trim()] as String? ?? word.trim();
  static String get notice => trainingNotice;
  static final Map<String, dynamic> _conceptIds =
      jsonDecode(trainingConceptIdsJson) as Map<String, dynamic>;
  static final List<Map<String, dynamic>> entries = List.unmodifiable(
    (jsonDecode(trainingCatalogJson) as List).map(
      (e) => Map<String, dynamic>.unmodifiable(e as Map<String, dynamic>),
    ),
  );

  static List<Map<String, dynamic>> of(PreviewKind kind) =>
      entries.where((e) => e['activity_type'] == kind.name).toList();

  static PreviewTrial? create(
    PreviewKind kind,
    int level,
    int seed, {
    bool learningOnly = false,
    bool recallOnly = false,
    List<String>? learnedWords,
  }) {
    var pool = of(kind);
    if (pool.isEmpty) return null;
    if (kind == PreviewKind.sentenceRoles) {
      pool = level == 0 ? pool.take(12).toList() : pool.skip(12).toList();
    }
    if (kind == PreviewKind.recognition && learnedWords != null) {
      pool = pool
          .where(
            (e) => learnedWords.every(
              (w) => (e['stimulus']['words'] as List).contains(w),
            ),
          )
          .toList();
    }
    final generated = pool.first['unit_type'] == 'generator_qa_case';
    if (generated &&
        !{
          PreviewKind.gridCopy,
          PreviewKind.netPuzzle,
          PreviewKind.ruleSwitch,
          PreviewKind.visualSearch,
        }.contains(kind)) {
      return null; // Existing independently written generator handles these rules.
    }
    if (kind == PreviewKind.netPuzzle) {
      pool = pool.where((e) => e['stimulus']['level'] == level).toList();
    }
    final e = pool[seed % pool.length];
    final p = e['stimulus'] as Map<String, dynamic>;
    final random = Random(seed);
    var text = p['text'] as String? ?? '';
    var choices = List<String>.from(p['choices'] as List? ?? []);
    int? answer = p['answer'] as int?;
    var learning = List<String>.from(p['learning'] as List? ?? []);
    String? answerText = p['answer_text'] as String?;
    var cells = <int>[];
    var reference = <int>[];
    var tiles = <int>[];
    var fixed = <int>[];
    var size = level + 2;
    switch (kind) {
      case PreviewKind.pairedRecall:
        final words = List<String>.from(p['words'] as List);
        final count = level + 1;
        learning = [
          for (var i = 0; i < count; i++)
            '${words[i * 2]} — ${words[i * 2 + 1]}',
        ];
        final probe = seed % count;
        text = '${words[probe * 2]}와 함께 나온 단어는 무엇인가요?';
        answerText = words[probe * 2 + 1];
      case PreviewKind.freeRecall:
        final next = pool[(seed + 1) % pool.length]['stimulus'] as Map;
        learning = recallOnly
            ? List.of(learnedWords ?? (throw StateError('Learning required')))
            : ([
                    ...List<String>.from(p['words'] as List),
                    ...List<String>.from(next['words'] as List),
                  ]..shuffle(random))
                  .take(freeRecallWordCounts[level.clamp(0, 2)])
                  .toList();
        text = '앞에서 학습한 단어를 떠올려 입력해 주세요.';
      case PreviewKind.recognition:
        final words = List<String>.from(p['words'] as List);
        learning = learnedWords == null
            ? words.take(level + 1).toList()
            : List.of(learnedWords);
        final old = seed.isEven;
        text = old
            ? learning[seed % learning.length]
            : words.firstWhere((w) => !learning.contains(w));
        choices = ['보았어요', '보지 않았어요'];
        answer = old ? 0 : 1;
      case PreviewKind.gridCopy:
        final (side, count) = gridCopyShapes[level.clamp(0, 2)];
        size = side;
        reference = connectedShape(size, count, random);
        text = '목표 모양을 보면서 빈 격자의 같은 칸을 채워 주세요.';
      case PreviewKind.netPuzzle:
        size = p['matrix_size'] as int;
        tiles = List<int>.from(p['tiles'] as List);
        fixed = List<int>.from(p['fixed_tiles'] as List);
        for (var i = 0; i < tiles.length; i++) {
          if (!fixed.contains(i)) {
            for (var turn = 0; turn < seed % 3; turn++) {
              tiles[i] = rotateNetTile(tiles[i]);
            }
          }
        }
        // Start with an actual puzzle, never an already solved auto-completion.
        if (validNet(tiles, size)) {
          final movable = List.generate(
            tiles.length,
            (i) => i,
          ).firstWhere((i) => !fixed.contains(i));
          tiles[movable] = rotateNetTile(tiles[movable]);
        }
        text = '잠금 표시가 없는 칸을 눌러 선을 돌리세요. 모든 칸을 끊김과 고리 없이 이어 주세요.';
      case PreviewKind.ruleSwitch:
        final shapeRule = seed.isEven;
        final circle = seed % 3 != 0;
        final count = 1 + seed % (level == 0 ? 2 : 3);
        final shape = circle ? '●' : '▲';
        text =
            '${shapeRule ? '규칙: 모양' : '규칙: 개수'}\n${List.filled(count, shape).join(' ')}';
        choices = shapeRule ? ['원', '삼각형'] : ['1개', '2개', if (level > 0) '3개'];
        answer = shapeRule ? (circle ? 0 : 1) : count - 1;
      case PreviewKind.visualSearch:
        size = level + 2;
        tiles = List.generate(
          size * size,
          (_) => random.nextInt(level == 0 ? 1 : 2),
        );
        final present = seed.isEven;
        if (present) tiles[random.nextInt(tiles.length)] = 2;
        text = '아래에 삼각형(▲)이 있나요?';
        choices = ['있어요', '없어요'];
        answer = present ? 0 : 1;
      default:
        break;
    }
    if (choices.isNotEmpty && answer != null) {
      // Keep the correct choice, select distractors, then randomize its position.
      final indices = [
        answer,
        ...List.generate(choices.length, (i) => i).where((i) => i != answer),
      ].take(min(choices.length, level + 2)).toList()..shuffle(random);
      choices = [for (final i in indices) choices[i]];
      answer = indices.indexOf(answer);
    }
    final signature = jsonEncode([
      e['id'],
      level,
      text,
      choices,
      answer,
      learning,
      reference,
      tiles,
      fixed,
      size,
      learningOnly,
      recallOnly,
    ]);
    var hash = 2166136261;
    for (final unit in signature.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0xffffffff;
    }
    return PreviewTrial(
      id: '${e['id']}:$level:${hash.toRadixString(16)}',
      condition: e['unit_type'] == 'generator_qa_case'
          ? '자체 생성 규칙 · 데모 수준'
          : '선별 한국어 콘텐츠',
      text: text,
      choices: choices,
      answer: answer,
      learning: learning,
      answerText: answerText,
      criticalLure: kind == PreviewKind.recognition && !learning.contains(text),
      studyConceptIds: [
        for (final word
            in kind == PreviewKind.pairedRecall
                ? List<String>.from(p['words'] as List).take((level + 1) * 2)
                : learning)
          if (_conceptIds[word] is String) _conceptIds[word] as String,
      ],
      probeConceptId: _conceptIds[text] as String?,
      level: level,
      cells: cells,
      referenceCells: reference,
      tiles: tiles,
      fixedTiles: fixed,
      matrixSize: size,
      imageAsset: p['image_asset'] as String?,
      selfCheck: p['self_check'] == true,
      manualLearning: p['manual_learning'] == true,
      learningOnly: learningOnly,
      recallOnly: recallOnly,
    );
  }
}

int rotateNetTile(int mask) => ((mask << 1) & 15) | (mask >> 3);

bool validNet(List<int> tiles, int size) {
  if (size < 2 || tiles.length != size * size) return false;
  var edges = 0;
  for (var i = 0; i < tiles.length; i++) {
    if (tiles[i] <= 0 || tiles[i] > 15) return false;
    for (final (bit, dx, dy, opposite) in [
      (1, 0, -1, 4),
      (2, 1, 0, 8),
      (4, 0, 1, 1),
      (8, -1, 0, 2),
    ]) {
      if (tiles[i] & bit == 0) continue;
      final x = i % size + dx, y = i ~/ size + dy;
      if (x < 0 ||
          x >= size ||
          y < 0 ||
          y >= size ||
          tiles[y * size + x] & opposite == 0) {
        return false;
      }
      edges++;
    }
  }
  final seen = <int>{0}, queue = <int>[0];
  while (queue.isNotEmpty) {
    final i = queue.removeLast();
    for (final (bit, offset) in [(1, -size), (2, 1), (4, size), (8, -1)]) {
      if (tiles[i] & bit != 0 && seen.add(i + offset)) queue.add(i + offset);
    }
  }
  return seen.length == tiles.length && edges ~/ 2 == tiles.length - 1;
}
