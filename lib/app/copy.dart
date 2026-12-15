import '../features/screening/domain/models.dart';
import '../features/screening/domain/q5_input.dart';
import '../features/screening/domain/analysis_failure.dart';

const demoBanner = '데모 결과 · 실제 분석 아님';
const modelBanner = '선별 참고 결과 · 진단 아님';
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
  AnalysisFailure.connection: '인터넷 연결을 확인하고 다시 시도해 주세요.\n하신 검사는 그대로 남아 있어요.',
  AnalysisFailure.timeout:
      '결과가 늦어지고 있어요.\n잠시 뒤 다시 시도해 주세요.\n하신 검사는 그대로 남아 있어요.',
  AnalysisFailure.serverUnavailable: '잠시 뒤 다시 시도해 주세요.\n하신 검사는 그대로 남아 있어요.',
  AnalysisFailure.sessionExpired: '시간이 오래 지나 결과를 받을 수 없어요.\n새 검사를 시작해 주세요.',
  AnalysisFailure.invalidInput: '검사 내용을 확인하지 못했어요.\n새 검사를 시작해 주세요.',
  AnalysisFailure.invalidResponse: '결과를 제대로 받지 못했어요.\n새 검사를 시작해 주세요.',
  AnalysisFailure.analysisFailed: '이번 검사는 분석하지 못했어요.\n새 검사를 시작해 주세요.',
  AnalysisFailure.unsupported: '지금은 검사를 진행할 수 없어요.\n처음 화면에서 다시 시작해 주세요.',
  AnalysisFailure.unknown: '하신 검사는 그대로 남아 있어요.\n다시 시도하거나 새 검사를 시작해 주세요.',
};
const guidelineFailureMessages = {
  'LLM_NOT_CONFIGURED': '서버의 AWS Bedrock 권한(또는 Bedrock API 키)과 모델 설정이 필요합니다.',
  'LLM_AUTH_ERROR': 'AWS Bedrock 자격 증명이 유효하지 않습니다. 서버 설정을 확인해주세요.',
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
const serviceNotice = '인지 변화를 살피는 선별검사예요.\n결과만으로 치매·경도인지장애를 확진할 수 없어요.';
const wordRecallName = '단어 회상';
const modelAnalysisComplete = '분석 완료';
const taskNames = {
  ScreeningTaskType.trailMakingB: '선 잇기',
  ScreeningTaskType.delayedRecall: wordRecallName,
  ScreeningTaskType.clockDrawing: '시계 그리기',
  ScreeningTaskType.pictureDescription: '그림 설명',
  ScreeningTaskType.semanticFluency: '동물 이름 말하기',
};
const domainNames = {
  'visuospatial': '시공간',
  'executive_function': '집행기능',
  'language': '언어',
  'semantic_memory': '의미 기억',
  'episodic_memory': '일화 기억 ($wordRecallName)',
  'processing_speed': '처리속도',
  'attention': '주의',
};
String taskStatusText(TaskStatus? status) => switch (status) {
  TaskStatus.notEvaluated => '미평가 · 결과 없음',
  TaskStatus.succeeded => '데모 분석 완료',
  TaskStatus.insufficientData => '평가 불가 · 데이터 부족',
  TaskStatus.failed => '분석 실패',
  TaskStatus.interrupted => '중단됨',
  TaskStatus.skipped => '미실시',
  TaskStatus.processing => '분석 중',
  TaskStatus.pending => '대기 중',
  null => '미평가 · 결과 없음',
};
String taskResultText(TaskResult result) =>
    result.qualityFlags.contains('motor_check_failed')
    ? '판정 보류 · 화면 조작이 어려움'
    : result.isModelResult && result.status == TaskStatus.succeeded
    ? modelAnalysisComplete
    : taskStatusText(result.status);
String pairedResultText(
  Q5Result? result, {
  required bool didTmt,
  required bool didRecall,
}) {
  if (result?.referenceOnly == true) {
    return '선 잇기와 회상을 함께 분석한 결과는 참고용이에요.';
  }
  final followUp = result?.followUpSuggested;
  if (didTmt && didRecall && followUp != null) {
    return followUp
        ? '이번 선별검사 결과, 인지기능에 대한 추가 상담과 검사를 권해요.'
        : '이번 선별검사에서는 인지기능이 양호한 것으로 나타났어요.';
  }
  if (result?.failed == true) {
    return '미평가 · 통합 분석에 오류가 발생했어요.';
  }
  return switch (result?.reason) {
    'disabled' => '미평가 · 이번 검사에서는 두 검사를 함께 분석하지 않았어요.',
    'missing_task' => '미평가 · 선 잇기와 회상을 모두 마쳐야 해요.',
    'missing_required_field' => '미평가 · 통합 분석에 필요한 측정값이 부족해요.',
    'tmt_b_aborted' => '미평가 · 선 잇기를 도중에 중단했어요.',
    'recall_aborted' => '미평가 · 회상을 도중에 중단했어요.',
    'session_expired' => '미평가 · 연결 시간이 끝났어요.\n새 검사를 시작해 주세요.',
    null when !didTmt || !didRecall => '미평가 · 선 잇기와 회상을 모두 마쳐야 해요.',
    _ => '미평가 · 통합 분석 결과가 없어요.',
  };
}

String domainStatusText(DomainResult domain) => switch (domain.status) {
  DomainStatus.notEvaluated => '미평가',
  DomainStatus.insufficientData => '평가 불가 · 데이터 부족',
  DomainStatus.evaluated => switch (domain.level) {
    followUpLevel => '추가 확인 권장 · 이 영역 활동을 먼저 해요',
    practiceLevel => '연습 권장 · 이 영역 활동을 먼저 해요',
    noSignalLevel => '이번 검사 기준에서 따로 권할 신호 없음',
    referenceLevel => '참고 결과 · 활동 추천에는 반영하지 않아요',
    'demo_practice_suggested' => '데모 예시 · 활동 안내',
    _ => '데모 예시',
  },
};
