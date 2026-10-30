/// Own Korean demo adapted from cognitive_health_data/references/demo/quiz.js.
/// Original English datasets are not bundled. These are practice items only.
enum ActivityKind { choice, memory, reaction }

class ActivityItem {
  const ActivityItem(
    this.id,
    this.domain,
    this.prompt, {
    this.kind = ActivityKind.choice,
    this.stimulus = '',
    this.choices = const [],
    this.answer = 0,
    this.inkColor,
    this.grid = false,
  });
  final String id, domain, prompt, stimulus;
  final ActivityKind kind;
  final List<String> choices;
  final int answer;
  final int? inkColor;
  final bool grid;
}

const activityContentVersion = 'ko_demo_journey_v1';
const activitySource = 'cognitive_health_data/references/demo/quiz.js';
const activityMemoryWords = ['사과', '기차', '우산', '바다', '연필', '토끼'];

const activityItems = [
  ActivityItem(
    'rotation_1',
    'visuospatial',
    '모양을 시계 방향으로 90° 돌린 모습을 고르세요.',
    stimulus: '■ □\n■ ■',
    choices: ['■ ■\n■ □', '■ ■\n□ ■', '□ ■\n■ ■', '■ □\n□ ■'],
    grid: true,
  ),
  ActivityItem(
    'rotation_2',
    'visuospatial',
    '모양을 시계 방향으로 90° 돌린 모습을 고르세요.',
    stimulus: '■ ■\n□ ■',
    choices: ['□ ■\n■ ■', '■ □\n■ ■', '■ ■\n■ □', '□ ■\n□ ■'],
    grid: true,
  ),
  ActivityItem(
    'color_1',
    'executive_function',
    '글자의 뜻 대신 글씨의 색을 고르세요.',
    stimulus: '빨강',
    inkColor: 0xff1769cc,
    choices: ['빨강', '파랑', '초록'],
    answer: 1,
  ),
  ActivityItem(
    'color_2',
    'executive_function',
    '글자의 뜻 대신 글씨의 색을 고르세요.',
    stimulus: '파랑',
    inkColor: 0xff17833a,
    choices: ['빨강', '파랑', '초록'],
    answer: 2,
  ),
  ActivityItem(
    'analogy_1',
    'language',
    '새 : 하늘 = 물고기 : ?',
    choices: ['바다', '숲', '산', '구름'],
  ),
  ActivityItem(
    'analogy_2',
    'language',
    '연필 : 쓰기 = 가위 : ?',
    choices: ['읽기', '자르기', '듣기', '걷기'],
    answer: 1,
  ),
  ActivityItem(
    'knowledge_1',
    'semantic_memory',
    '1년은 몇 개의 달로 이루어져 있나요?',
    choices: ['10개', '11개', '12개', '14개'],
    answer: 2,
  ),
  ActivityItem(
    'knowledge_2',
    'semantic_memory',
    '물이 얼면 무엇이 되나요?',
    choices: ['수증기', '얼음', '모래', '소금'],
    answer: 1,
  ),
  ActivityItem(
    'memory_1',
    'episodic_memory',
    '단어를 기억한 뒤 떠올려 보세요.',
    kind: ActivityKind.memory,
  ),
  ActivityItem(
    'reaction_1',
    'processing_speed',
    '초록색 원이 나타나면 반응 버튼을 누르세요.',
    kind: ActivityKind.reaction,
  ),
  ActivityItem(
    'reaction_2',
    'processing_speed',
    '다시 한번 초록색 원이 나타나면 반응하세요.',
    kind: ActivityKind.reaction,
  ),
  ActivityItem(
    'attention_1',
    'attention',
    '가운데 화살표의 방향을 고르세요.',
    stimulus: '← ← → ← ←',
    choices: ['왼쪽', '오른쪽'],
    answer: 1,
  ),
  ActivityItem(
    'attention_2',
    'attention',
    '가운데 화살표의 방향을 고르세요.',
    stimulus: '→ → ← → →',
    choices: ['왼쪽', '오른쪽'],
  ),
];
