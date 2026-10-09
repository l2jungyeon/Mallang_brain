# 02. Flutter 구조와 데이터 모델 — 설계 제안

## 1. 기본 선택

기존 프로젝트 구조와 라이브러리가 있다면 유지한다. 없는 경우 Material 3, ChangeNotifier, 기본 Navigator로 시작한다. 기능 규모가 커지면 기존 구조를 근거로 Riverpod/go_router 등을 검토하되 초기 Mock 단계의 필수 조건으로 삼지 않는다.

SDK·플러그인 버전은 이 문서에 고정하지 않는다. Codex는 설치된 Flutter/Dart, pubspec.yaml, pubspec.lock을 먼저 확인한다. 네트워크·오디오·일시 파일 관련 패키지는 해당 단계에서 현재 공식 문서와 호환성을 확인한 뒤 추가한다.

Flutter 공식 가이드의 UI/data 분리와 Repository 경계를 적용하되, 작은 MVP에 불필요한 계층·코드 생성기를 추가하지 않는다.

## 2. 권장 경로

```text
lib/
  main.dart
  app/app.dart
  app/app_config.dart
  app/app_theme.dart
  core/errors/app_failure.dart
  features/home/home_screen.dart
  features/screening/domain/task_type.dart
  features/screening/domain/screening_session.dart
  features/screening/domain/task_input.dart
  features/screening/domain/screening_result.dart
  features/screening/domain/screening_module.dart
  features/screening/data/mock_screening_module.dart
  features/screening/data/api_screening_module.dart
  features/screening/presentation/screening_controller.dart
  features/screening/presentation/task_intro_screen.dart
  features/screening/presentation/cdt_screen.dart
  features/screening/presentation/picture_description_screen.dart
  features/screening/presentation/semantic_fluency_screen.dart
  features/results/result_screen.dart
  features/guideline/guideline_repository.dart
  features/programs/program_repository.dart
  features/programs/program_list_screen.dart
  features/programs/program_play_screen.dart
assets/mock/screening_completed.json
assets/mock/screening_partial.json
assets/mock/programs.json
test/
```

경로는 권장안이다. 모든 빈 파일을 미리 만들지 않고 구현 단계에 필요한 파일만 만든다. 기존 `ScreeningTaskType`, `ScreeningResult`, `ScreeningModule`, `MockScreeningModule`이 있으면 의미와 계약을 확인해 재사용한다.

## 3. 책임 경계

- View: 화면, 사용자 입력, controller 상태 표시. 모델·네트워크 처리를 build에서 실행하지 않는다.
- ScreeningController: 세션, 현재 검사, 진행·중단·재시도 상태, 입력 유효성, 완료 조건. 결과 계산 자체는 module/repository에 위임한다.
- ScreeningModule: 검사 입력을 분석 요청으로 넘기고 결과를 반환하는 교체 가능한 경계. UI 위젯을 만들지 않는다.
- Repository: 세션·분석 job·프로그램·가이드라인에 대한 데이터 출처. 필요에 따라 작은 인터페이스로 시작한다.
- Input collector: canvas/recorder/timer를 소유하며 분석 모드와 무관하게 같은 입력을 만든다.
- Backend: ASR, 특징 추출, ViT/RF 등 추론, 결과 집계, 영역 매핑, LLM, 콘텐츠 API.

Mock과 API는 같은 분석 계약을 사용한다. 실제 collector를 구현한 2~3단계에서도 분석은 Mock일 수 있으므로 '입력 수집은 실제, 분석은 데모'를 화면에 구분해서 표시한다.

## 4. 인터페이스 의미

개념적인 계약이며 이 Dart 조각은 그대로 컴파일되는 완성 소스가 아니다.

```dart
abstract class ScreeningModule {
  Future<AnalysisHandle> submit(SessionInput input);
  Future<AnalysisSnapshot> getStatus(String analysisId);
  Future<void> cancel(String analysisId);
}
```

`submit`은 analysisId를 반환한다. Mock은 결정적인 fixture를 고정된 짧은 지연 후 반환한다. API는 서버 job ID로 조회한다. 취소는 best effort이며 controller가 취소 후 도착한 응답을 무시한다. 필요하면 repository 안에서 polling을 감추되 UI에는 processing/succeeded/failed/partial/cancelled 상태를 전달한다.

무작위 정상/주의 결과는 사용하지 않는다. 테스트에 쓸 fixture 선택을 설정으로 주입한다. 실제 모드에서 네트워크 오류가 나면 실패 상태를 유지한다.

## 5. 핵심 모델

| 모델 | 필수 개념 |
|---|---|
| ScreeningTaskType | clock_drawing, picture_description, semantic_fluency; 확장 trail_making_b, delayed_recall |
| ScreeningSession | localSessionId, optional serverSessionId, schemaVersion, protocolId, analysisMode, task order, lifecycle status |
| TaskAttempt | taskType, attemptId, inputStatus, taskAnalysisStatus, 시작·종료, durationMs, qualityFlags, inputRef |
| AnalysisSnapshot | analysisId, jobStatus, taskResults, domains, guidelineStatus, guideline, recommendations |
| TaskResult | taskType, attemptId, status, scoringSystem, nullable rawScore/maxScore, metrics, qualityFlags, modelVersion |
| DomainResult | domainId, status, nullable level, supportingTasks, limitations, mappingVersion |
| Guideline | overallSummary, domainGuidance, taskNotes, limitations, nextSteps, provenance |
| Program | id, domainIds, title, instructions, difficulty, estimatedDurationSec, stimulus, recommendationReason |

입력 완료 상태와 분석 상태를 분리한다. Flutter 측 local file path를 서버 참조로 쓰지 않는다. enum 모르는 값은 파싱 오류 또는 명시적인 unsupported 상태로 처리한다.

`analysisMode`: mock / real. `jobStatus`: queued / processing / succeeded / partial / failed / cancelled.
`inputStatus`: not_started / collecting / completed / interrupted / skipped / invalid.
`taskAnalysisStatus`: pending / processing / succeeded / insufficient_data / failed / skipped / interrupted.
`domainStatus`: evaluated / not_evaluated / insufficient_data.
`level`: null 또는 서버의 검증된 체계 값. 초기 Mock의 예시는 clinical label이 아닌 demo 표현을 사용한다.

신뢰도는 모델별 정의가 확정될 때만 출력한다. softmax 확률을 개인 진단 신뢰도로 바꾸지 않는다. 값이 없으면 숫자를 만들지 않고 '신뢰도 정보 없음'으로 표시한다.

## 6. 상태와 내비게이션

세션 상태: idle → instruction → collecting → submitting → processing → result. 실패/중단은 recoverableError 또는 cancelled로 분기한다.

controller에 현재 attempt와 session generation token을 보관한다. submit 연속 탭을 막고, 이전 세션의 늦은 HTTP 응답은 버린다. 안내로 뒤로 이동할 때 검사 진행 중이면 종료 여부를 묻고 recorder/timer를 정리한다. 완료 후 다시 시작은 모든 임시 상태를 초기화한 새 session으로 만든다.

첫 3개 검사에서는 각 입력 완료 후 다음 검사로 이동하고, 마지막에 session 전체를 분석한다. 개별 추론을 조기에 수행하는 최적화는 후속 단계에서 검토한다.

## 7. 입력 수집 상세

### CDT

- 이미지 canvas 크기와 aspect ratio, 배경·선 색·두께·PNG export 규격을 protocol에 기록한다.
- `(x, y)`는 0~1 정규화 좌표로 저장하고 logical canvas width/height와 export width/height도 보존한다.
- 점마다 `elapsedMs`를 세션이 아닌 해당 검사 시작 시점 기준 monotonic clock으로 기록한다.
- pointer down/move/up/cancel과 strokeId를 기록한다. UI 리빌드·회전에 canvas 상태가 사라지지 않도록 한다.
- undo는 삭제 이벤트와 원본 흔적을 보존하거나, UI에서 비활성화한다. 다시 그리기는 새 attempt를 만든다. 정책 확정 전 조용히 stroke를 삭제하지 않는다.
- 이미지와 stroke를 같은 attemptId로 묶는다. JSON의 NaN/Infinity·범위 밖 좌표를 차단한다.
- stroke 성능 분석은 UI 기능과 별개다. 입력 장치 차이의 임상 해석을 앱이 추론하지 않는다.

### 음성

- 권한 상태→준비→녹음→정지→파일 확인→완료. 빈/0바이트 파일은 제출하지 않는다.
- 녹음 codec, sample rate, channels, duration을 기록하고 서버 수용 형식과 합의한다. .wav 확장자만 붙여 다른 codec을 WAV로 위장하지 않는다.
- 첫 구현 후보는 서버 수용 가능한 mono WAV PCM16이며, 실제 plugin 지원·sample rate를 확인해야 한다. 지원되지 않으면 서버 변환 계약을 문서화한다.
- 시간이 필요한 SFT는 monotonic 경과시간을 기준으로 남은 시간을 계산하고, 종료 시 자동 정지한다.
- permission denied/permanently denied, 앱 background, recorder exception, file write failure를 UI로 전달한다.
- 앱 종료·취소·재녹음 시 파일 보관/삭제를 정리한다. 재빌드에서 녹음을 시작하지 않는다.

## 8. 개발 설정

선택적 설정 예: `ANALYSIS_MODE=mock|real`, `API_BASE_URL`, `DEMO_PROTOCOL_ID`. 초기 기본값은 mock이고 real 전환은 명시적이어야 한다. 잘못된 설정을 silent mock으로 바꾸지 않는다.

Android emulator에서 호스트 서버 접근 주소 예는 `http://10.0.2.2:8000`이다. PC의 localhost와 emulator의 localhost는 다르다. 실기기는 접근 가능한 PC LAN 주소나 HTTPS endpoint를 사용한다. INTERNET 권한과 개발 HTTP 허용은 해당 단계에서 확인하며 개발 예외를 release에 그대로 적용하지 않는다. 서버 비밀키는 dart-define으로도 넣지 않는다.

## 9. 공식 참고

2026-10-06 확인. 사용 중 SDK·플러그인의 현재 문서를 실제 구현 때 재확인한다.

- https://docs.flutter.dev/app-architecture/guide
- https://docs.flutter.dev/app-architecture/recommendations
- https://docs.flutter.dev/cookbook/networking
- https://docs.flutter.dev/ui/accessibility
- https://docs.flutter.dev/testing/overview
- https://developer.android.com/studio/run/emulator-networking-address

## 10. 2단계 실제 구현 경계 — 2026-10-09

- `CdtProtocol`에 자유 시계용 demo_cdt_v1, 논리 canvas 320×320, export 640×640, 흰 배경·검은 선·논리 두께 3을 둔다. 임상 지시 시각·채점 기준은 없다.
- `CdtDrawingController`가 attempt별 Stopwatch와 stroke를 소유한다. 화면에는 고정 논리 canvas를 FittedBox로 표시하므로 재빌드/화면 크기 변경에도 좌표계가 유지된다. down/move/up/cancel 좌표는 0~1이며 영역 밖 move/up은 가장자리로 제한한다. NaN/Infinity는 받지 않는다.
- 단일 pointer의 완료 획만 제출할 수 있다. 터치 점 하나도 실제 점으로 렌더링한다. cancel된 획은 원본 기록과 quality flag를 남기고 PNG·화면 그림에서는 제외한다. active pointer가 있는 동안 export를 시작하지 않는다.
- `CdtExporter`/`PngCdtExporter`는 위젯 캡처 대신 stroke snapshot으로 PNG를 만든다. 화면의 `CdtPainter`도 같은 `paintCdt` 함수를 쓴다. snapshot은 제출 시점에 고정되며 duration_ms는 해당 attempt 시작부터 제출까지의 monotonic 경과시간이다.
- `TaskAttempt.cdtInput`은 PNG bytes와 불변 `CdtDrawingSnapshot`을 함께 보유한다. 완료된 PNG는 원본 bytes를 앱 내 미리보기로 확인한다. 파일·원본 로그·외부 전송은 없다.
- 다시 그리기는 기존 attempt를 interrupted로 남기고 새 ID/collector/clock으로 시작한다. controller는 검사 진행 인덱스와 전체 attempt 이력을 분리하고 분석 모듈에는 완료된 최신 3개 attempt만 전달한다.
- export 동안 입력·중복 제출·다시 그리기를 잠근다. 실패하면 같은 그림을 유지하고 제출을 다시 허용한다. 이탈/배경 전환/dispose는 clock과 collector를 종료하고 늦은 export 결과를 무시한다.
