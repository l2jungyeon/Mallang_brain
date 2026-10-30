/// Small, app-authored Korean bank derived from the task shapes in
/// cognitive_health_data/references. It is deliberately separate from the
/// upstream English rows: no upstream question text is redistributed here.
/// Each item is reviewed for one answer and can be replaced by a licensed
/// importer later.
class KoreanChoiceItem {
  const KoreanChoiceItem({
    required this.id,
    required this.kind,
    required this.prompt,
    required this.choices,
    required this.answer,
    this.domain = 'language',
    this.skills = const [],
    this.level = 0,
  });
  final String id, kind, prompt;
  final List<String> choices;
  final int answer;
  final String domain;
  final List<String> skills;
  final int level;
}

const koreanChoiceBank = <KoreanChoiceItem>[
  KoreanChoiceItem(
    id: 'ko_analogy_001',
    kind: 'analogy',
    prompt: '새 : 하늘 = 물고기 : ?',
    choices: ['바다', '숲', '산', '구름'],
    answer: 0,
    skills: ['semantic_relation'],
  ),
  KoreanChoiceItem(
    id: 'ko_analogy_002',
    kind: 'analogy',
    prompt: '연필 : 쓰기 = 가위 : ?',
    choices: ['읽기', '자르기', '듣기', '걷기'],
    answer: 1,
    skills: ['semantic_relation'],
  ),
  KoreanChoiceItem(
    id: 'ko_analogy_003',
    kind: 'analogy',
    prompt: '아침 : 해 = 밤 : ?',
    choices: ['달', '비', '바람', '꽃'],
    answer: 0,
    skills: ['semantic_relation'],
  ),
  KoreanChoiceItem(
    id: 'ko_analogy_004',
    kind: 'analogy',
    prompt: '손 : 장갑 = 발 : ?',
    choices: ['양말', '모자', '안경', '허리띠'],
    answer: 0,
    skills: ['semantic_relation'],
  ),
  KoreanChoiceItem(
    id: 'ko_analogy_005',
    kind: 'analogy',
    prompt: '병원 : 의사 = 학교 : ?',
    choices: ['요리사', '선생님', '기사', '농부'],
    answer: 1,
    skills: ['semantic_relation'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_001',
    kind: 'trivia',
    prompt: '1년은 몇 개의 달로 이루어져 있나요?',
    choices: ['10개', '11개', '12개', '14개'],
    answer: 2,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_002',
    kind: 'trivia',
    prompt: '물이 얼면 무엇이 되나요?',
    choices: ['수증기', '얼음', '모래', '소금'],
    answer: 1,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_003',
    kind: 'trivia',
    prompt: '봄 다음에 오는 계절은 무엇인가요?',
    choices: ['겨울', '가을', '여름', '장마'],
    answer: 2,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_004',
    kind: 'trivia',
    prompt: '비가 올 때 주로 사용하는 물건은 무엇인가요?',
    choices: ['우산', '부채', '수건', '돋보기'],
    answer: 0,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_005',
    kind: 'trivia',
    prompt: '기차가 다니는 길은 무엇인가요?',
    choices: ['철도', '수도', '인도', '공항'],
    answer: 0,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
  KoreanChoiceItem(
    id: 'ko_trivia_006',
    kind: 'trivia',
    prompt: '불을 끄고 방을 밝힐 때 사용하는 것은 무엇인가요?',
    choices: ['전등', '냉장고', '시계', '의자'],
    answer: 0,
    domain: 'semantic_memory',
    skills: ['semantic_retrieval'],
  ),
];

List<KoreanChoiceItem> koreanItemsOf(String kind) =>
    koreanChoiceBank.where((item) => item.kind == kind).toList(growable: false);

const koreanLexicalPairs = <({String word, bool isWord})>[
  (word: '시장', isWord: true),
  (word: '우체국', isWord: true),
  (word: '나무', isWord: true),
  (word: '바누덥', isWord: false),
  (word: '도누멉', isWord: false),
  (word: '가루빔', isWord: false),
];

const koreanMemoryPairs = <(String, String)>[
  ('열쇠', '서랍'),
  ('우산', '가방'),
  ('안경', '식탁'),
  ('모자', '상자'),
  ('책', '책장'),
  ('신발', '현관'),
  ('수건', '욕실'),
  ('꽃', '화병'),
];

const koreanRecallWords = [
  '사과',
  '기차',
  '우산',
  '바다',
  '연필',
  '토끼',
  '시장',
  '우체국',
  '나무',
  '장갑',
  '시계',
  '꽃',
];
