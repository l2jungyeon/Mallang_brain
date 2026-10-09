import '../features/screening/domain/models.dart';
import '../features/screening/data/mock_screening_module.dart';

const demoBanner = '데모 결과 · 실제 분석 아님';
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
      '그림을 보고 설명하는 입력 화면의 자리입니다. 이번 단계에서는 검사 그림을 제공하거나 음성을 녹음하지 않습니다.',
  ScreeningTaskType.semanticFluency:
      '범주에 속하는 단어를 말하는 입력 화면의 자리입니다. 이번 단계에서는 제한 시간을 측정하거나 음성을 녹음하지 않습니다.',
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
String domainStatusText(DomainResult domain) => switch (domain.status) {
  DomainStatus.notEvaluated => '미평가',
  DomainStatus.insufficientData => '평가 불가 · 데이터 부족',
  DomainStatus.evaluated =>
    domain.level == 'demo_practice_suggested' ? '데모 예시 · 활동 안내' : '데모 예시',
};
