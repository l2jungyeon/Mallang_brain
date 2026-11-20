import '../features/screening/domain/models.dart';
import '../features/screening/domain/analysis_failure.dart';
import '../features/screening/data/mock_screening_module.dart';

const demoBanner = '데모 결과 · 실제 분석 아님';
const modelBanner = '실제 모델 분석 포함 · 진단 아님';
const analysisFailureTitles = {
  AnalysisFailure.connection: '서버에 연결하지 못했습니다',
  AnalysisFailure.timeout: '응답 대기 시간이 지났습니다',
  AnalysisFailure.serverUnavailable: '서버가 잠시 응답하기 어렵습니다',
  AnalysisFailure.sessionExpired: '검사 연결이 만료되었습니다',
  AnalysisFailure.invalidInput: '검사 입력을 다시 확인해야 합니다',
  AnalysisFailure.invalidResponse: '분석 결과를 확인할 수 없습니다',
  AnalysisFailure.analysisFailed: '분석을 완료하지 못했습니다',
  AnalysisFailure.unsupported: '검사 요청을 진행할 수 없습니다',
  AnalysisFailure.unknown: '분석을 불러오지 못했습니다',
};
const analysisFailureMessages = {
  AnalysisFailure.connection: '인터넷과 서버 연결을 확인한 뒤 분석을 다시 시도해주세요. 검사 입력은 유지됩니다.',
  AnalysisFailure.timeout:
      '서버에서 처리가 계속되고 있을 수 있습니다. 잠시 기다린 뒤 분석을 다시 시도해주세요. 검사 입력은 유지됩니다.',
  AnalysisFailure.serverUnavailable: '잠시 기다린 뒤 분석을 다시 시도해주세요. 검사 입력은 유지됩니다.',
  AnalysisFailure.sessionExpired:
      '서버에서 이전 검사 요청을 찾을 수 없습니다. 같은 요청을 다시 보내지 않고 새 검사를 시작해주세요.',
  AnalysisFailure.invalidInput:
      '입력 파일이나 검사 정보를 확인하지 못했습니다. 새 검사를 시작해 다시 입력해주세요.',
  AnalysisFailure.invalidResponse:
      '검사 요청과 결과 정보를 확인하지 못해 결과를 표시하지 않았습니다. 새 검사를 시작해주세요.',
  AnalysisFailure.analysisFailed:
      '이번 검사 요청의 분석이 실패했습니다. 결과를 정상으로 바꾸지 않고 새 검사를 안내합니다.',
  AnalysisFailure.unsupported:
      '검사 안내와 전송 설정을 확인한 뒤 다시 시작해주세요. 같은 문제가 계속되면 검사를 중단해주세요.',
  AnalysisFailure.unknown: '검사 입력은 유지됩니다. 분석을 다시 시도하거나 새 검사를 시작해주세요.',
};
const guidelineFailureMessages = {
  'LLM_NOT_CONFIGURED': '서버의 LLM 설정(OpenAI 키 또는 AWS Bedrock 권한)과 모델이 필요합니다.',
  'LLM_AUTH_ERROR':
      'LLM 인증 정보(OpenAI 키 또는 AWS 자격 증명)가 유효하지 않습니다. 서버 설정을 확인해주세요.',
  'LLM_PERMISSION_ERROR': '해당 모델 또는 API 요청 권한을 확인해주세요.',
  'LLM_QUOTA_EXHAUSTED': 'LLM 사용 한도나 결제 한도에 도달했습니다. 설정을 확인한 뒤 다시 시도해주세요.',
  'LLM_RATE_LIMIT': 'LLM 요청이 일시적으로 제한됐습니다. 잠시 기다린 뒤 다시 시도해주세요.',
  'LLM_MODEL_UNAVAILABLE': '설정한 모델을 찾을 수 없거나 프로젝트에 접근 권한이 없습니다.',
  'LLM_REQUEST_ERROR': 'LLM 서비스가 요청 형식을 거절했습니다. 모델과 서버 요청 설정을 확인해야 합니다.',
  'LLM_TIMEOUT': '가이드라인 생성 제한 시간을 초과했습니다.',
  'LLM_CONNECTION_ERROR': '서버에서 LLM 서비스에 연결하지 못했습니다. 네트워크·프록시 설정을 확인해주세요.',
  'LLM_INCOMPLETE': 'LLM 답변이 완성되지 않았습니다. 출력 한도와 모델 설정을 확인해야 합니다.',
  'LLM_REFUSED': 'LLM이 안내문 생성을 거절했습니다.',
  'LLM_INVALID_OUTPUT': '생성된 답변의 형식을 확인하지 못해 표시하지 않았습니다.',
  'LLM_FACT_MISMATCH': '생성된 설명이 검사 상태·미평가 정보와 일치하지 않아 표시하지 않았습니다.',
  'LLM_UNSAFE_OUTPUT': '생성된 설명에 허용하지 않은 표현이 있어 표시하지 않았습니다.',
  'LLM_PROVIDER_ERROR': 'LLM 요청이 실패했습니다. 서버의 API 상태를 확인해주세요.',
};
const serviceNotice =
    '이 서비스는 인지기능 변화를 살펴보는 선별검사와 인지 활동을 제공합니다. 검사 결과만으로 치매 또는 경도인지장애를 확진할 수 없습니다.';
const taskNames = {
  ScreeningTaskType.trailMakingB: '선 잇기 (TMT-B)',
  ScreeningTaskType.delayedRecall: '지연 회상',
  ScreeningTaskType.clockDrawing: '시계 그리기 (CDT)',
  ScreeningTaskType.pictureDescription: '그림 설명',
  ScreeningTaskType.semanticFluency: '의미 유창성 (SFT)',
};
const taskInstructions = {
  ScreeningTaskType.clockDrawing:
      '시계 그림을 직접 입력합니다. Demo protocol · 지정 시각과 임상 채점 기준은 확정하지 않았습니다.',
  ScreeningTaskType.pictureDescription:
      '자체 데모 그림을 보고 설명을 녹음합니다. 서버 음성 모델이 연결되면 말하기·쉬기 패턴을 분석합니다(말 내용 전사 없음).',
  ScreeningTaskType.semanticFluency: '60초 동안 범주에 속하는 단어를 말하며 녹음합니다. 서버 음성 모델이 연결되면 말하기·쉬기 패턴을 분석합니다(단어 채점 없음).',
  ScreeningTaskType.trailMakingB:
      '숫자와 글자를 번갈아 잇는 TMT-B 입력 화면을 준비 중입니다. 현재는 구조 확인용 placeholder입니다.',
  ScreeningTaskType.delayedRecall:
      '단어 학습 후 지연 회상을 연결하는 단계입니다. 현재 입력·채점은 구조 확인용 placeholder입니다.',
};
const domainNames = {
  'visuospatial': '시공간',
  'executive_function': '집행기능',
  'language': '언어',
  'semantic_memory': '의미 기억',
  'episodic_memory': '일화 기억 (지연 회상)',
  'processing_speed': '처리속도',
  'attention': '주의',
};
const scenarioNames = {
  MockScenario.completed: '정상 데모',
  MockScenario.partial: '부분 결과 데모',
  MockScenario.error: '오류 데모 (첫 조회 실패 → 재시도 성공)',
};
String taskStatusText(TaskStatus? status) => switch (status) {
  TaskStatus.notEvaluated => '미평가 · 결과 없음',
  TaskStatus.succeeded => '데모 분석 완료',
  TaskStatus.insufficientData => '평가 불가 · 데이터 부족',
  TaskStatus.failed => '분석 실패',
  TaskStatus.interrupted => '중단됨',
  TaskStatus.skipped => '미평가 · 건너뜀',
  TaskStatus.processing => '분석 중',
  TaskStatus.pending => '대기 중',
  null => '미평가 · 결과 없음',
};
String taskResultText(TaskResult result) =>
    result.isModelResult && result.status == TaskStatus.succeeded
    ? '모델 분석 완료'
    : taskStatusText(result.status);
String domainStatusText(DomainResult domain) => switch (domain.status) {
  DomainStatus.notEvaluated => '미평가',
  DomainStatus.insufficientData => '평가 불가 · 데이터 부족',
  DomainStatus.evaluated =>
    domain.level == 'demo_practice_suggested' ? '데모 예시 · 활동 안내' : '데모 예시',
};
