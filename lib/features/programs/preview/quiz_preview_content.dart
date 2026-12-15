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
    '두 도형이 같은 모양인지 고르세요.\n돌린 것은 같고, 뒤집은 것은 달라요.',
    ['${_pebl}rotation'],
  ),
  QuizPreviewSpec(
    PreviewKind.matrixRotation,
    '행렬 회전',
    '시공간',
    '패턴을 기억하고 기억 완료를 누르세요.\n새 패턴이 90° 돌린 모양이면 같다고 고르세요.',
    ['${_pebl}matrixrotation'],
  ),
  QuizPreviewSpec(
    PreviewKind.corsi,
    '공간 순서 기억',
    '시공간·작업기억',
    '빛나는 위치를 순서대로 기억하세요.\n정순은 같은 순서, 역순은 반대로 눌러요.',
    ['${_pebl}corsi'],
  ),
  QuizPreviewSpec(
    PreviewKind.tower,
    '탑 옮기기',
    '집행기능',
    '목표 그림처럼 공을 옮기세요.\n기둥 두 개를 차례로 눌러 맨 위 공을 옮겨요.\n'
        '기둥 용량은 왼쪽부터 3·2·1개예요.\n같아지면 끝나요.',
    ['${_pebl}tol'],
  ),
  QuizPreviewSpec(
    PreviewKind.stroop,
    '글씨 색 고르기',
    '집행기능',
    '단어 뜻이 아니라 글씨 색을 고르세요.\n뜻과 색은 같을 수도, 다를 수도 있어요.',
    ['${_pebl}stroop-color'],
  ),
  QuizPreviewSpec(
    PreviewKind.goNoGo,
    '반응·멈추기',
    '집행기능·주의',
    '화면의 반응 규칙을 확인하세요.\n표적이 아니면 누르지 말고 기다려요.',
    ['${_pebl}gonogo', '${_js}go-nogo'],
  ),
  QuizPreviewSpec(
    PreviewKind.heartsFlowers,
    '하트·꽃 규칙',
    '집행기능',
    '하트는 같은 쪽, 꽃은 반대쪽을 누르세요.\n가운데를 보다가 나오면 바로 눌러요.',
    ['${_js}hearts-and-flowers'],
  ),
  QuizPreviewSpec(
    PreviewKind.flanker,
    '가운데 화살표',
    '주의·집행기능',
    '가운데 화살표 방향만 고르세요.',
    ['${_js}arrow-flanker'],
  ),
  QuizPreviewSpec(PreviewKind.analogy, '관계 유추', '언어', '두 단어의 관계에 맞는 답을 고르세요.', [
    'cognitive_health_data/bundled/catalog.json',
  ]),
  QuizPreviewSpec(
    PreviewKind.lexical,
    '단어 판단',
    '언어',
    '나오는 글자가 단어인지 아닌지 고르세요.',
    ['${_pebl}lexicaldecision'],
  ),
  QuizPreviewSpec(
    PreviewKind.trivia,
    '생활 지식',
    '의미기억',
    '질문에 맞는 답을 고르세요.\n정답 여부는 기억력 평가가 아니에요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.freeRecall,
    '단어 자유 회상',
    '일화기억',
    '하나씩 나오는 단어를 기억하세요.\n잠시 뒤 띄어쓰기나 쉼표로 구분해 적어요.',
    ['${_pebl}freerecall'],
  ),
  QuizPreviewSpec(
    PreviewKind.pairedRecall,
    '단어쌍 기억',
    '일화기억',
    '나오는 단어 짝을 기억하세요.\n단서를 보고 짝 단어를 적어요.',
    ['${_pebl}pairedassociates'],
  ),
  QuizPreviewSpec(
    PreviewKind.recognition,
    '연관 단어 기억하기',
    '일화기억',
    '단어를 차례로 기억해 보세요.\n앞에서 본 단어인지 고르세요.\n본 단어 목록은 끝날 때까지 그대로예요.',
    ['${_js}false-memory'],
  ),
  QuizPreviewSpec(
    PreviewKind.simpleReaction,
    '단순 반응',
    '처리속도',
    '보라 원이 나오면 바로 누르세요.\n미리 누르면 틀려요.',
    ['${_pebl}srt'],
  ),
  QuizPreviewSpec(
    PreviewKind.choiceReaction,
    '선택 반응',
    '처리속도',
    '표적(A·D)과 같은 버튼을 빨리 누르세요.',
    ['${_pebl}crt'],
  ),
  QuizPreviewSpec(
    PreviewKind.digitSymbol,
    '숫자·기호 대응',
    '처리속도',
    '대응표를 보고 숫자의 짝 기호를 고르세요.',
    ['${_pebl}digitsymbol'],
  ),
  QuizPreviewSpec(
    PreviewKind.continuousAttention,
    '연속 반응 (X 제외)',
    '지속 주의',
    'X가 아닌 글자가 나오면 누르세요.\nX에는 누르지 말고 기다려요.',
    ['${_pebl}pcpt'],
  ),
  QuizPreviewSpec(
    PreviewKind.vigilance,
    '지속 주의 (글자 표적)',
    '지속 주의',
    '원은 휴식, 십자는 준비 신호예요.\nX에만 누르고 다른 글자는 두세요.',
    ['${_pebl}vigilance'],
  ),
  QuizPreviewSpec(
    PreviewKind.spatialCue,
    '공간 단서',
    '주의 전환',
    '가운데 십자를 보세요.\nX가 실제로 나온 쪽 버튼을 누르세요.\n단서는 틀리거나 양쪽일 수 있어요.',
    ['${_js}spatial-cueing'],
  ),
];

const trainingSpecs = [
  QuizPreviewSpec(
    PreviewKind.pictureNaming,
    '그림 이름 떠올리기',
    '언어',
    '그림 이름을 소리 내어 말해 보세요.\n말한 이름을 적으면 채점해요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.pictureChoice,
    '그림 이름 고르기',
    '언어',
    '그림에 맞는 이름을 고르세요.',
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
    '그림이 어느 분류에 속하는지 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.storyRecall,
    '읽은 이야기 기억하기',
    '일화기억',
    '짧은 이야기를 읽고 읽었어요를 누르세요.\n이야기가 가려지면 질문에 답해요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.gridCopy,
    '보면서 모양 채우기',
    '시공간',
    '목표를 보면서 같은 칸을 채우세요.\n외우지 않아도 돼요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.netPuzzle,
    '선 이어 맞추기',
    '시공간·계획',
    '움직이는 타일을 눌러 돌리세요.\n끊김·고리 없이 모두 이어지면 끝나요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.ruleSwitch,
    '규칙 바꿔 고르기',
    '집행기능',
    '화면에 적힌 지금 규칙으로 답하세요.\n모양·개수 규칙이 번갈아 나와요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
  QuizPreviewSpec(
    PreviewKind.visualSearch,
    '목표 모양 찾기',
    '주의',
    '여러 모양 속에 목표가 있는지 고르세요.',
    ['cognitive_health_data/bundled/catalog.json'],
  ),
];

class QuizPreviewRepository {
  const QuizPreviewRepository();
  List<QuizPreviewSpec> load() => [...quizPreviewSpecs, ...trainingSpecs];
}
