import 'quiz_preview_content.dart';

/// Short demonstration conditions; durations are not clinical norms.
class PreviewProtocol {
  const PreviewProtocol({
    this.fixationMs = 500,
    this.cueMs = 300,
    this.learningMs = 2000,
    this.gapMs = 250,
    this.delayMs = 1000,
    this.responseMs = 3000,
    this.limitGeneralResponses = true,
    this.attentionDisplayMs = 250,
  });
  final int fixationMs, cueMs, learningMs, gapMs, delayMs, responseMs;
  final bool limitGeneralResponses;
  final int attentionDisplayMs;
  String get id => 'source_informed_gui_v2';
}

class PreviewTrial {
  const PreviewTrial({
    required this.condition,
    this.text = '',
    this.choices = const [],
    this.answer,
    this.go = true,
    this.side = 0,
    this.cueSide = -1,
    this.learning = const [],
    this.sequence = const [],
    this.cells = const [],
    this.referenceCells = const [],
    this.angle = 0,
    this.mirror = false,
    this.color = 0xff245fbd,
    this.answerText,
    this.criticalLure = false,
    this.goal = const [],
    this.reverse = false,
    this.id = '',
    this.level = 0,
    this.practice = false,
    this.matrixSize = 5,
    this.initialPegs = towerInitial,
    this.learningOnly = false,
    this.recallOnly = false,
    this.variant = 0,
    this.foreperiodMs,
  });
  final String condition, text;
  final List<String> choices, learning;
  final List<int> sequence, cells, referenceCells;
  final int? answer;
  final bool go, mirror, criticalLure, reverse;
  final int side, cueSide, angle, color;
  final String? answerText;
  final List<List<int>> goal;
  final String id;
  final int level, matrixSize;
  final bool practice, learningOnly, recallOnly;
  final List<List<int>> initialPegs;
  final int variant;
  final int? foreperiodMs;
}

const _same = ['같은 모양', '다른 모양'];
const _directions = ['왼쪽', '오른쪽'];
const _yesNo = ['보았어요', '보지 않았어요'];
const corsiPositions = <(double, double)>[
  (.05, .12),
  (.42, .02),
  (.78, .18),
  (.12, .47),
  (.48, .34),
  (.79, .56),
  (.02, .82),
  (.38, .74),
  (.75, .88),
];
const towerCapacities = [3, 2, 1];
const towerInitial = <List<int>>[
  [0, 1],
  [2],
  [],
];
const matrixReference = [0, 2, 6, 14, 21];
List<int> rotateMatrix(List<int> cells) =>
    [for (final i in cells) (i % 5) * 5 + 4 - i ~/ 5]..sort();

// Korean demo translation of the bundled MIT citizen list, in source order.
// Translation equivalence has not been validated; preserve the source LICENSE.
const drmStudyWords = [
  '미합중국',
  '남자',
  '사람',
  '미국인',
  '나라',
  '이방인',
  '국민',
  '국가',
  '투표',
  '애국자',
  '국기',
  '유권자',
  '외국인',
  '정부',
  '미국',
];

List<PreviewTrial> buildPreviewTrials(
  PreviewKind kind,
  int sample, {
  bool peblGoNoGo = false,
}) {
  final shift = sample % 2;
  switch (kind) {
    case PreviewKind.mentalRotation:
      return [
        for (var i = 0; i < 4; i++)
          PreviewTrial(
            condition: i.isEven ? '동일 회전' : '거울상',
            angle: [45, 90, 135, 180][(i + shift) % 4],
            mirror: i.isOdd,
            choices: _same,
            answer: i.isEven ? 0 : 1,
          ),
      ];
    case PreviewKind.matrixRotation:
      final rotated = rotateMatrix(matrixReference);
      return [
        PreviewTrial(
          condition: '90도 회전 일치',
          referenceCells: matrixReference,
          cells: rotated,
          choices: _same,
          answer: 0,
        ),
        PreviewTrial(
          condition: '회전 불일치',
          referenceCells: matrixReference,
          cells: [for (final i in rotated) i == rotated.first ? 0 : i],
          choices: _same,
          answer: 1,
        ),
      ];
    case PreviewKind.corsi:
      return [
        PreviewTrial(
          condition: '정순 2개',
          sequence: shift == 0 ? [0, 4] : [2, 6],
        ),
        PreviewTrial(
          condition: '역순 3개',
          sequence: shift == 0 ? [0, 4, 2] : [2, 6, 8],
          reverse: true,
        ),
      ];
    case PreviewKind.tower:
      return [
        const PreviewTrial(
          condition: '목표 배치 1',
          goal: [
            [0],
            [2, 1],
            [],
          ],
        ),
        const PreviewTrial(
          condition: '목표 배치 2',
          goal: [
            [2, 0],
            [1],
            [],
          ],
        ),
      ];
    case PreviewKind.stroop:
      return [
        const PreviewTrial(
          condition: '일치 파랑',
          text: '파랑',
          color: 0xff245fbd,
          choices: ['빨강', '파랑', '초록'],
          answer: 1,
        ),
        const PreviewTrial(
          condition: '불일치 파랑',
          text: '빨강',
          color: 0xff245fbd,
          choices: ['빨강', '파랑', '초록'],
          answer: 1,
        ),
        const PreviewTrial(
          condition: '일치 초록',
          text: '초록',
          color: 0xff157a3b,
          choices: ['빨강', '파랑', '초록'],
          answer: 2,
        ),
        const PreviewTrial(
          condition: '불일치 초록',
          text: '파랑',
          color: 0xff157a3b,
          choices: ['빨강', '파랑', '초록'],
          answer: 2,
        ),
      ];
    case PreviewKind.goNoGo:
      return [
        for (var i = 0; i < 8; i++)
          PreviewTrial(
            condition: peblGoNoGo
                ? (i < 4 ? '글자 P에 반응' : '규칙 역전: R에 반응')
                : '원에 반응 · 팔각형에는 멈춤',
            text: peblGoNoGo
                ? (i % 4 == 3 ? (i < 4 ? 'R' : 'P') : (i < 4 ? 'P' : 'R'))
                : (i % 4 == 3 ? 'stop' : 'circle'),
            go: i % 4 != 3,
            side: (i + shift) % 4,
            choices: ['반응'],
            answer: 0,
          ),
      ];
    case PreviewKind.heartsFlowers:
      return [
        for (var i = 0; i < 4; i++)
          PreviewTrial(
            condition: i < 2 ? '하트: 같은 쪽' : '꽃: 반대쪽',
            text: i < 2 ? 'heart' : 'flower',
            side: i % 2,
            choices: _directions,
            answer: i < 2 ? i % 2 : 1 - i % 2,
          ),
      ];
    case PreviewKind.flanker:
      return [
        for (var i = 0; i < 4; i++)
          PreviewTrial(
            condition: i < 2 ? '일치' : '불일치',
            text: i < 2
                ? (i.isEven ? 'left_same' : 'right_same')
                : (i.isEven ? 'left_conflict' : 'right_conflict'),
            choices: _directions,
            answer: i % 2,
          ),
      ];
    case PreviewKind.analogy:
      return [
        const PreviewTrial(
          condition: '자체 한국어 문항',
          text: '연필 : 쓰기 = 가위 : ?',
          choices: ['자르기', '듣기', '걷기', '읽기'],
          answer: 0,
        ),
        const PreviewTrial(
          condition: '자체 한국어 문항',
          text: '새 : 둥지 = 벌 : ?',
          choices: ['바다', '벌집', '동굴', '구름'],
          answer: 1,
        ),
      ];
    case PreviewKind.lexical:
      return [
        for (final word in ['사과', '바누덥', '기차', '도누멉'])
          PreviewTrial(
            condition: '미보정 한국어 시연 자극',
            text: word,
            choices: ['단어', '비단어'],
            answer: ['사과', '기차'].contains(word) ? 0 : 1,
          ),
      ];
    case PreviewKind.trivia:
      return [
        const PreviewTrial(
          condition: '자체 한국어 문항',
          text: '물이 얼면 무엇이 되나요?',
          choices: ['얼음', '모래', '수증기', '소금'],
          answer: 0,
        ),
        const PreviewTrial(
          condition: '자체 한국어 문항',
          text: '1년은 몇 개월인가요?',
          choices: ['10개월', '11개월', '12개월', '14개월'],
          answer: 2,
        ),
      ];
    case PreviewKind.freeRecall:
      return [
        PreviewTrial(
          condition: '순차 학습 후 자유 회상',
          learning: shift == 0 ? ['사과', '기차', '우산'] : ['모자', '바다', '연필'],
        ),
      ];
    case PreviewKind.pairedRecall:
      return [
        const PreviewTrial(
          condition: '정방향 단서 회상',
          learning: ['열쇠 — 서랍', '우산 — 가방'],
          text: '열쇠와 짝을 이룬 단어는?',
          answerText: '서랍',
        ),
        const PreviewTrial(
          condition: '역방향 단서 회상',
          learning: ['안경 — 식탁', '모자 — 상자'],
          text: '상자와 짝을 이룬 단어는?',
          answerText: '모자',
        ),
      ];
    case PreviewKind.recognition:
      return [
        const PreviewTrial(
          condition: '학습 항목',
          learning: drmStudyWords,
          text: '남자',
          choices: _yesNo,
          answer: 0,
        ),
        const PreviewTrial(
          condition: '미제시 연관 유인어',
          text: '시민',
          criticalLure: true,
          choices: _yesNo,
          answer: 1,
        ),
        const PreviewTrial(
          condition: '미제시 무관 단어',
          text: '연필',
          choices: _yesNo,
          answer: 1,
        ),
        const PreviewTrial(
          condition: '학습 항목',
          text: '나라',
          choices: _yesNo,
          answer: 0,
        ),
      ];
    case PreviewKind.simpleReaction:
      return [
        for (var i = 0; i < 4; i++)
          const PreviewTrial(
            condition: '자극 탐지',
            text: 'circle',
            choices: ['반응'],
            answer: 0,
          ),
      ];
    case PreviewKind.choiceReaction:
      return [
        for (var i = 0; i < 4; i++)
          PreviewTrial(
            condition: '자극·버튼 대응',
            text: i.isEven ? 'A' : 'D',
            choices: ['A', 'D'],
            answer: i % 2,
          ),
      ];
    case PreviewKind.digitSymbol:
      return [
        for (final number in [2, 5, 9, 3])
          PreviewTrial(
            condition: '숫자 → 기호 (역방향 mode)',
            text: '$number',
            choices: ['○', '△', '□', '◇', '＋', '×', '＝', '∩', '∪'],
            answer: number - 1,
          ),
      ];
    case PreviewKind.continuousAttention:
      return [
        for (final letter in ['A', 'B', 'C', 'X', 'D', 'A', 'C', 'B', 'D', 'A'])
          PreviewTrial(
            condition: 'X에는 멈춤 · 그 외 반응',
            text: letter,
            choices: ['반응'],
            go: letter != 'X',
            answer: 0,
          ),
      ];
    case PreviewKind.vigilance:
      return [
        for (final letter in ['X', 'K', 'X', 'Z'])
          PreviewTrial(
            condition: 'X에만 반응',
            text: letter,
            choices: ['반응'],
            go: letter == 'X',
            answer: 0,
          ),
      ];
    case PreviewKind.spatialCue:
      return [
        for (var i = 0; i < 6; i++)
          PreviewTrial(
            condition: i < 2
                ? '유효 단서'
                : i < 4
                ? '무효 단서'
                : '중립 단서',
            text: 'X',
            side: i % 2,
            cueSide: i < 2
                ? i % 2
                : i < 4
                ? 1 - i % 2
                : 2,
            choices: _directions,
            answer: i % 2,
          ),
      ];
  }
}

const drmStimulusLicense = r'''
MIT License

Copyright (c) 2023 jspsych

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

''';
