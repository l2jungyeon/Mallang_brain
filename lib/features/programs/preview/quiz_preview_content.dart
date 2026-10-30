/// Source-informed task definitions. Korean fixtures and short protocols are demos.
enum PreviewKind {
  mentalRotation,
  matrixRotation,
  corsi,
  tower,
  stroop,
  goNoGo,
  heartsFlowers,
  flanker,
  analogy,
  lexical,
  trivia,
  freeRecall,
  pairedRecall,
  recognition,
  simpleReaction,
  choiceReaction,
  digitSymbol,
  continuousAttention,
  vigilance,
  spatialCue,
  pictureNaming,
  pictureChoice,
  sentenceRoles,
  categoryChoice,
  storyRecall,
  gridCopy,
  netPuzzle,
  ruleSwitch,
  visualSearch,
}

class QuizPreviewSpec {
  const QuizPreviewSpec(
    this.kind,
    this.title,
    this.domain,
    this.instruction,
    this.sourcePaths,
  );
  final PreviewKind kind;
  final String title, domain, instruction;
  final List<String> sourcePaths;
  String get limitation => switch (kind) {
    PreviewKind.recognition =>
      '관련된 한국어 단어를 익히고, 앞에서 본 단어인지 확인하는 활동입니다. 원본 연상 규준과 동일한 검사가 아닙니다.',
    PreviewKind.analogy ||
    PreviewKind.trivia => '선별 한국어 콘텐츠와 자체 문항을 사용합니다. 출처·규준과 앱의 난이도는 구분합니다.',
    PreviewKind.lexical => '자체 한국어 단어/비단어 예제이며 어휘 친숙도·난이도는 미보정입니다.',
    PreviewKind.goNoGo =>
      '두 소스의 protocol을 별도 선택합니다. 짧은 demo이며 원본 반복수·시간·정확한 자극 위치와 다를 수 있습니다.',
    _ =>
      '핵심 수행 규칙을 반영한 짧은 demo입니다. 자체 자극·단축 회차·터치 입력으로 원본 연구/임상 검사와 동등하지 않습니다.',
  };
}

const _pebl = 'cognitive_health_data/references/sources/pebl/battery/';
const _js =
    'cognitive_health_data/references/sources/jspsych-timelines/packages/';
const quizPreviewSpecs = [
  QuizPreviewSpec(
    PreviewKind.mentalRotation,
    '도형 회전',
    '시공간',
    '두 평면 도형이 회전만 한 같은 도형인지, 거울상인 다른 도형인지 고르세요.',
    ['${_pebl}rotation'],
  ),
  QuizPreviewSpec(
    PreviewKind.matrixRotation,
    '행렬 회전',
    '시공간',
    '5×5 패턴을 기억하고 기억 완료 버튼을 누르세요. 가려진 뒤 새 패턴이 좌/우 90° 회전한 모양이면 같은 모양을 고르세요.',
    ['${_pebl}matrixrotation'],
  ),
  QuizPreviewSpec(
    PreviewKind.corsi,
    '공간 순서 기억',
    '시공간·작업기억',
    '자동으로 강조되는 위치를 기억하세요. 정순은 같은 순서, 역순은 반대 순서로 누르세요.',
    ['${_pebl}corsi'],
  ),
  QuizPreviewSpec(
    PreviewKind.tower,
    '탑 옮기기',
    '집행기능',
    '위 목표 그림처럼 공을 배치하세요. 출발 기둥과 도착 기둥을 차례로 눌러 맨 위 공 하나만 옮깁니다. '
        '기둥 용량은 왼쪽부터 3·2·1개입니다. 목표와 같아지면 자동 완료됩니다.',
    ['${_pebl}tol'],
  ),
  QuizPreviewSpec(
    PreviewKind.stroop,
    '글씨 색 고르기',
    '집행기능',
    '단어 뜻이 아니라 실제 글씨 색을 고르세요. 뜻과 색이 같거나 다를 수 있습니다.',
    ['${_pebl}stroop-color'],
  ),
  QuizPreviewSpec(
    PreviewKind.goNoGo,
    '반응·멈추기',
    '집행기능·주의',
    '선택한 protocol의 반응 규칙을 확인하세요. 비표적에는 아무 버튼도 누르지 말고 기다리세요.',
    ['${_pebl}gonogo', '${_js}go-nogo'],
  ),
  QuizPreviewSpec(
    PreviewKind.heartsFlowers,
    '하트·꽃 규칙',
    '집행기능',
    '하트가 나오면 같은 쪽, 꽃이 나오면 반대쪽 버튼을 누르세요. 중앙을 보다가 자극에 반응하세요.',
    ['${_js}hearts-and-flowers'],
  ),
  QuizPreviewSpec(
    PreviewKind.flanker,
    '가운데 화살표',
    '주의·집행기능',
    '주변 방향과 관계없이 가운데 화살표의 방향을 고르세요.',
    ['${_js}arrow-flanker'],
  ),
  QuizPreviewSpec(
    PreviewKind.analogy,
    '관계 유추',
    '언어',
    '제시된 두 단어의 관계에 맞는 답을 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.lexical,
    '단어 판단',
    '언어',
    '자동 제시되는 글자가 단어인지 비단어인지 고르세요.',
    ['${_pebl}lexicaldecision'],
  ),
  QuizPreviewSpec(
    PreviewKind.trivia,
    '생활 지식',
    '의미기억',
    '질문에 맞는 답을 고르세요. 지식 문제 정답은 기억 능력의 임상 평가가 아닙니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.freeRecall,
    '단어 자유 회상',
    '일화기억',
    '한 번에 하나씩 나오는 단어를 기억하세요. 지연 후 기억한 단어를 공백이나 쉼표로 구분해 입력하세요.',
    ['${_pebl}freerecall'],
  ),
  QuizPreviewSpec(
    PreviewKind.pairedRecall,
    '단어쌍 기억',
    '일화기억',
    '자동 제시되는 단어쌍을 기억하세요. 이후 단서와 짝을 이룬 단어를 입력하세요.',
    ['${_pebl}pairedassociates'],
  ),
  QuizPreviewSpec(
    PreviewKind.recognition,
    '연관 단어 기억하기',
    '일화기억',
    '단어를 차례로 기억해 보세요. 다음 단어가 앞에서 본 단어인지 선택하세요. 이미 학습한 목록은 확인이 끝날 때까지 유지됩니다.',
    ['${_js}false-memory'],
  ),
  QuizPreviewSpec(
    PreviewKind.simpleReaction,
    '단순 반응',
    '처리속도',
    '중앙을 보고 기다리다가 원이 나타나면 반응 버튼을 누르세요. 출현 시점은 자동입니다.',
    ['${_pebl}srt'],
  ),
  QuizPreviewSpec(
    PreviewKind.choiceReaction,
    '선택 반응',
    '처리속도',
    '표적 A 또는 D와 같은 버튼을 빠르게 누르세요.',
    ['${_pebl}crt'],
  ),
  QuizPreviewSpec(
    PreviewKind.digitSymbol,
    '숫자·기호 대응',
    '처리속도',
    '위 대응표를 참고해 숫자와 짝인 기호를 선택하세요. 숫자→기호 mode입니다.',
    ['${_pebl}digitsymbol'],
  ),
  QuizPreviewSpec(
    PreviewKind.continuousAttention,
    '연속 반응 (X 제외)',
    '지속 주의',
    'X가 아닌 모든 글자에 반응하세요. X에는 누르지 말고 다음 시행까지 기다리세요.',
    ['${_pebl}pcpt'],
  ),
  QuizPreviewSpec(
    PreviewKind.vigilance,
    '지속 주의 (글자 표적)',
    '지속 주의',
    '원은 휴식, 십자는 준비 신호입니다. 그 뒤 X가 나오면 반응하고 다른 글자에는 누르지 마세요.',
    ['${_pebl}vigilance'],
  ),
  QuizPreviewSpec(
    PreviewKind.spatialCue,
    '공간 단서',
    '주의 전환',
    '중앙 십자를 보세요. 단서 뒤 X가 나온 실제 위치의 버튼을 누르세요. 단서가 틀리거나 양쪽을 가리킬 수 있습니다.',
    ['${_js}spatial-cueing'],
  ),
];

const trainingSpecs = [
  QuizPreviewSpec(
    PreviewKind.pictureNaming,
    '그림 이름 떠올리기',
    '언어',
    '그림의 이름을 말한 뒤 정답을 확인하세요. 발화는 자동 채점하지 않습니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.pictureChoice,
    '그림 이름 고르기',
    '언어',
    '그림에 맞는 이름을 고르세요. 자유 이름대기와 다른 선택형 활동입니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.sentenceRoles,
    '문장 속 사람 찾기',
    '언어',
    '문장을 읽고 누가 주거나 받았는지 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.categoryChoice,
    '생활 분류',
    '의미기억',
    '그림이 생활에서 어느 분류에 속하는지 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.storyRecall,
    '읽은 이야기 기억하기',
    '일화기억',
    '짧은 이야기를 읽고 읽었어요를 누르세요. 이야기가 가려진 뒤 질문에 답하세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.gridCopy,
    '보면서 모양 채우기',
    '시공간',
    '목표를 보면서 같은 위치를 채우고 확인하세요. 기억 과제가 아닙니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.netPuzzle,
    '선 이어 맞추기',
    '시공간·계획',
    '고정되지 않은 타일을 눌러 돌리세요. 모든 칸을 끊김과 고리 없이 연결하면 완료됩니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.ruleSwitch,
    '규칙 바꿔 고르기',
    '집행기능',
    '화면에 적힌 현재 규칙으로 답하세요. 모양과 개수 규칙이 번갈아 나옵니다.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.visualSearch,
    '목표 모양 찾기',
    '주의',
    '여러 모양 속에서 목표가 있는지 찾아 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
];

class QuizPreviewRepository {
  const QuizPreviewRepository();
  List<QuizPreviewSpec> load() => [...quizPreviewSpecs, ...trainingSpecs];
}
