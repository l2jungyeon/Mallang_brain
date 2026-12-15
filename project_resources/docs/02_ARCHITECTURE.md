# 02. Flutter 구조와 데이터 모델

## 데이터 폴더 통합 — 2026-10-30

인지 건강 데이터는 프로젝트 루트의 `cognitive_health_data/`에서 관리한다. `bundled/`(앱용 JSON/그림/NOTICE), `curation/`(선별 설정/폐기 이력), `references/`(기존 과제/라이선스), `tools/`(가공/검증), `raw/`(Git 제외 개발 캐시)로 나눈다. Flutter에는 bundled와 bundled/images만 등록한다. 기존 `lib/`의 생성 Dart 공급 파일·자체 문항 코드·실행기와 `test/`는 코드 경계로 유지한다. 모듈 API와 추천/난이도 동작은 변경하지 않았다. [실제 경로·명령](../../cognitive_health_data/README.md).

## 선별 콘텐츠 경계 — 2026-10-30 구현

연구 폴더를 바탕으로 `cognitive_health_data/curation/training_curations.json`과 검증된 공개 원자료를 개발 도구에서 가공한다. 산출물은 `cognitive_health_data/bundled/`의 JSON·PNG·NOTICE와 동일 카탈로그를 포함하는 `training_catalog.g.dart`다. 앱 실행 중 다운로드·번역·콘텐츠 DB 연결은 없다. 입력/출력 계약과 파서·source checksum은 [콘텐츠 안내](../../cognitive_health_data/README.md)를 따른다.

`TrainingCatalog` → 기존 `LocalProgramContentRepository` → 추천/난이도 정책 → `AdaptiveSession` → 공통 preview controller/renderer 경계를 유지한다. 기존 20유형에 새 9유형을 더해 29유형을 실행한다. 300개는 고정 132·학습 세트 72·생성 QA 사례 96으로 구분한다. 원본 규준은 `concepts.json`에 보존하고 앱 난이도·임상 점수로 사용하지 않는다.

그림 이름 자기 확인은 correct=null로 기록해 오답률 근거에서 제외한다. 이야기는 수동 학습 완료 후 본문을 가리고, 연관 단어는 블록 내 동일 학습 목록과 실제 회상 간격·개념 ID를 유지한다. 격자 선택/선 회전은 revision으로 중복·이전 문항 입력을 막고 이미지 오류는 기술 중단으로 기록한다. 새 화면은 `preview/training_visuals.dart`, 콘텐츠 선택은 `training_catalog.dart`에 둔다. 원문 입력·음성·개인 기록을 새 DB/로그에 저장하지 않는다. 기존 HTTP/ScreeningModule/LLM 계약은 변경하지 않았다.

선별검사 문항은 별도다. 팀 검사 풀이 미제공이므로 실제 어휘/그림과의 개념 중복 검사는 후속이다. 아래 20유형/외부 데이터 연결 예정 설명은 이 절 이전 이력이다.

## 콘텐츠 DB와 개인 상태 수명 — 2026-10-30 확정

DB는 콘텐츠 repository의 문제·정답/판정·정적 난이도·출처/버전 관리용으로만 계획한다. 개인 검사/활동/LLM 결과·유형별 수준·익명 수행 통계는 DB에 넣지 않는다. 콘텐츠는 파일/개발 도구에서 검증해 앱에 포함하고 DB 제품/시점은 미정이다. `MemoryProgramHistoryRepository.shared`와 최근 완료 결과는 같은 프로세스에서 재사용하고 완전 종료 후 초기화한다. 검사 완료 전 일반 프로그램 진입을 막고 홈 복귀로 결과가 사라지지 않도록 앱 범위 상태를 보완해야 한다. 현재 홈에는 검사 없는 진입이 남아 있어 아직 이 정책을 구현한 것은 아니다. 검사 임시 입력과 서버 job은 기존 취소/만료 수명을 따르고 강제 종료 즉시 모든 파일이 삭제된다고 보장하지 않는다. [확정표](../development_plan/00_DECISIONS.md), [콘텐츠 DB 계획](../development_plan/07_DATA_AND_PERSISTENCE.md). 아래 과거 영구 이력 저장 제안보다 이 결정을 우선한다.

## 다영역·적응형 프로그램 — 2026-10-23

- `program_journey_screen.dart`는 홈/결과의 공통 진입점이다. HTTP 카탈로그 실패는 오류·재시도로 유지하고 로컬 성공으로 바꾸지 않는다.
- `adaptive_program.dart`: 20유형 capability·영역·세부 능력, 검사 근거 매핑, 예상 900초 회차, 오답률 자동 난이도 정책, 수행·시간 이력 repository. 정오 판정된 answered만 오답률 분모로 사용한다. 평가된 영역과 성공한 supporting task만 보강 근거로 사용한다. 미평가는 일반 영역으로 함께 활동한다.
- `adaptive_content.dart`: `ProgramContentRepository`가 고정 문항과 seeded 생성 문제를 동일한 `PreviewTrial`로 공급한다. id/수준/연습 여부/자극·정답·학습·행렬 크기·기둥 상태·시간 조건과 `ProgramActivity`의 영역/skills/예상 시간/출처/언어/버전을 사용한다. 새 데이터셋은 이 repository 구현으로 연결한다.
- `adaptive_session.dart`: 고유 회차·block·재시도 ID, 중복 기록 차단, 본 활동의 다음 문제 생성, 선행 학습/회상과 실제 간격. 별도 연습 문제·수동 난이도 API는 제공하지 않는다. 단어 묶음은 회상까지 유지하고 유형별 오답률로 다음 문제의 수준을 독립 관리한다.
- `preview/`의 controller·renderer를 실제 프로그램에서도 재사용한다. 일반 응답은 자율 시간, 무반응 판정이 있는 주의·억제만 12초 창이다. 표시 post-frame 후 monotonic clock 측정, 고정 하단 응답 패널, background/뒤로가기 중단을 적용한다.
- `MemoryProgramHistoryRepository.shared`: 앱 실행 중 회차 사이의 난이도·관찰 창·시행 기록·시간 추정을 이어준다. 프로세스 종료 복원/DB 저장은 없다. 원본 입력 문자열·음성·그림·전사문은 프로그램 이력에 저장하지 않고 screening 점수도 수정하지 않는다.

기존 `program_journey.dart`는 이전 13활동의 회귀 참조로 남고 앱 라우트에서는 새 흐름을 사용한다. 아래 이전 단계 설명보다 이 절이 우선한다.

## Mock 분석과 OpenAI 설명 분리

backend/app/guidelines.py의 설정/Responses provider/서비스/출력 검증을 분리했다. 분석 job의 불변 snapshot으로 검사·영역 상태만 allowlist하여 보내고 원본·식별자·점수·자유 텍스트는 제외한다. 서버가 result_revision과 LLM 출처·모델·프롬프트/스키마 버전을 붙인다. LLM은 분석 상태/추천/점수를 변경하지 않는다.

서버는 job별 asyncio 생성 작업 하나를 보관하고 terminal 결과와 guideline pending을 먼저 반환한다. 별도 retry endpoint는 같은 revision·Idempotency-Key를 사용하고 자동 생성 포함 최대 3회다. 취소·TTL·삭제·shutdown 시 로컬 작업을 취소한다. 외부 요청이 이미 수신된 경우 원격 취소/과금 취소는 보장하지 않는다.

선택적 GuidelineRetryModule을 ApiScreeningModule과 placeholder adapter가 제공한다. ScreeningController는 SessionStage.result를 유지한 채 가이드라인을 별도 조회하고 세션 generation/revision으로 늦은 응답을 막는다. UI는 고정 Mock 설명과 OpenAI가 Mock을 설명한 경우를 구분한다. 기본 GUIDELINE_MODE=mock은 기존 경로를 유지한다. 아래 LLM 미구현 절은 과거 기록이다.

## 이전 결과·13활동 통합 흐름 — 현재 실행기는 상단 참고

ScreeningFlow의 결과 아래 GuidelineContent를 직접 배치한다. 별도 가이드라인/영역별 활동 목록 라우트는 제거하고 홈과 결과 모두 ProgramJourneyScreen으로 연결한다. ProgramRepository의 로컬/HTTP 카탈로그는 그대로 주입하며 오류는 재시도로 표시한다.

program_content.dart는 제공 demo/quiz.js를 참고한 자체 한국어 13개 ActivityItem(선택·기억·반응)과 출처/버전을 분리한다. ProgramJourneyPlan.compose는 카탈로그가 지원하는 영역의 콘텐츠를 묶고 승인 recommendation의 카탈로그 ID·영역 교집합→evaluated/demo_practice_suggested→기본 순서로 구성한다. 미평가를 정상·저하로 바꾸거나 임상 기준으로 난이도를 조절하지 않는다.

ProgramJourneyController는 ready→active→feedback→다음 활동/완료와 interrupted를 관리한다. 새 회차마다 새 attemptId를 만들고 항목 ID로 중복·늦은 입력을 막는다. 주입형 monotonic clock으로 응답 시간을 기록하고 반응 과제의 대기/신호/시간초과를 계산한다. 화면의 단일 timer는 종료·background·dispose에 정리한다. 응답은 메모리만 사용하고 screening 입력/결과나 서버 점수에 합치지 않는다. renderer는 3개 지원 종류만 다루며 준비할 콘텐츠가 없으면 시작을 차단한다.

이하 날짜별 절은 단계 당시 구현/설계 이력입니다. 현재 코드 경계는 위 OpenAI·통합 흐름과 아래 HTTP 절, 상태·검증은 [Progress](../../Progress.md)를 우선합니다. 과거의 서버/LLM/활동 미구현 표현을 현재 상태로 간주하지 않습니다.

## 4단계 실제 HTTP 경계 — 2026-10-16

AppConfig(ANALYSIS_MODE=mock|http, API_BASE_URL origin)로 연결 방식을 선택한다. HTTP의 분석 출처도 mock이며 파서는 실제 모드를 아직 수용하지 않는다. ApiClient는 timeout/취소·같은 생성 키 재전송·원문 없는 오류 처리를 담당한다. ApiScreeningModule은 입력 파일 snapshot·서버 session/attempt/asset ID 매핑·job 조회/취소를 구현한다. SessionRequestLifecycle.releaseSession으로 업로드가 settle된 뒤 세션 파일을 삭제한다.

ProgramRepository는 typed ProgramSummary 목록/상세와 로컬/API 구현을 주입한다. 결과 타입은 버전·limitations·추천을 보존한다. 사용자 프로그램 경로는 카탈로그로 연속 회차를 구성하고, OpenAI 생성/조회/재시도는 위 독립 설명 경계로 처리한다. 서버는 backend/app과 OpenAPI를 사용하고 원본은 검증 후 보관하지 않는다. 실행·제한은 [서버 안내](../../backend/README.md)를 따른다. 아래 10-15 점검은 구현 전 이력이다.

## 세 모듈 확장성 점검 — 2026-10-15

[모듈 연결 설계](06_MODULE_INTEGRATION.md)에 실제 코드 근거·연결 흐름·데이터셋 도입·서버 LLM 경계와 단계별 보완을 정리했다. 기존 Plan/Execution과 submit/getStatus/cancel은 재사용한다. capability는 현재 전역 Mock 지원 값이며 실제 분석 모드별 검증은 후속 작업이다.

현재 결과 파서는 mock만 수용하고 fixture의 모델/매핑 버전과 recommendations를 타입에 보존하지 않는다. ProgramRepository는 Map 목록이고 화면에서 Mock을 직접 생성한다. guideline은 결과 Map을 표시하며 별도 생성/재조회 경계가 없다. 따라서 클래스 구현체 교체만으로 실제 모델·개인 추천·퀴즈 실행·LLM 연결이 끝나는 것은 아니다.

후속에는 입력→모델 adapter→정규화/영역 매핑→승인 추천을 서버에서 분리하고 LLM은 승인 결과의 설명만 생성한다. 퀴즈 콘텐츠 공급과 renderer/활동 controller는 별도로 두며 활동 성적을 screening score에 합산하지 않는다. 이 점검은 문서 작업이고 연결 코드는 아직 추가하지 않았다.

제공된 cognitive_health_data/references는 앱 assets가 아닌 콘텐츠/소스 패키지다. JSONL 유추·Trivia 텍스트·PEBL/TypeScript 소스·한국어 demo를 유형별 adapter로 구분하고 ProgramDefinition/StimulusItem으로 정규화한다. 폴더 executive→앱 executive_function, 의미 기억 중심 long_term_memory→semantic_memory alias는 콘텐츠 분류용으로 명시한다. 첫 matrix_rotation renderer와 활동 controller는 demo/quiz.js의 2문항을 기준으로 구현하고 나머지 유형은 실제 지원 전까지 차단한다. 상세 포맷/출처/시간 계약은 06 문서에 있다.

## 3단계 실제 녹음 구조 — 2026-10-09

기본 3개 계획, ChangeNotifier/Navigator, CDT와 ScreeningModule 경계를 유지한다. 아래 2.5단계 기록의 음성 placeholder는 실제 수집기로 교체했다. TMT-B/회상은 여전히 미지원이다.

- audio_input.dart: AudioProtocol, 요청/recorder 보고/파일 확인 출처별 AudioFacts, identity·임시 파일 참조·시간을 담는 AudioCapture. TaskAttempt.audioInput과 metadata serializer에 연결한다.
- audio_ports.dart: RecorderPort, AudioPlayerPort, AudioFileStore를 분리한다. production은 record/permission_handler/audioplayers/path_provider, 테스트는 fake다. Android 외 환경은 현재 권한 unsupported로 처리한다.
- AudioCaptureController: 준비→권한→시작→녹음→정지→검증→확인/재생→제출. 작업을 직렬화하고 닫힌 controller의 늦은 응답은 완료 상태를 만들지 않는다. 정지/시간 종료를 중복 호출하지 않는다. OS recorder pause/예상하지 않은 stop도 중단이다.
- 성공한 녹음 시작 시각을 원점으로 남은 시간을 계산한다. 세션 시각은 ScreeningExecution의 monotonic clock이다. PD는 수동 정지 + 개발용 최대 120초, SFT는 데모 동물 범주 + 30초 제한이다. 설정으로 변경 가능하며 임상 규준이 아니다. 시간 종료도 파일 검증·사용자 제출 후에만 completed다.
- permission 요청 중 inactive는 대화상자로 처리한다. 녹음 시작/녹음/정지/검증/제출 중 inactive 또는 세션 paused/hidden/detached는 중단이다. 재생 중 inactive는 재생을 정리하고 설정 복귀 시 권한을 확인한다.
- 제출 전 파일은 audio controller 소유다. session/attempt/step/protocol 일치를 확인한 제출에서 세션으로 이전한다. 이후 collector.close는 recorder/player만 해제하고 제출 파일은 보존한다. 세션 종료·취소·새 세션·dispose에서 세션 파일을 삭제한다. 재녹음은 이전 시도를 interrupted/invalid로 남기고 새 attempt를 만든다.
- 앱 cache의 mallang_audio_v1/run_*/audio_*.wav만 소유/삭제한다. 첫 파일 생성 시 이전 프로세스의 run 디렉터리를 정리하고 강제 종료 후 세션 복원은 하지 않는다. 정리 실패는 flag로 보존하며 raw/path 예외를 로그에 출력하지 않는다. OS cache eviction은 즉시 삭제 보장이 아니다.
- wav_validator.dart는 PCM16 WAV 구조·파일 길이·header duration을 확인한다. 발화/무음/단어/임상 품질은 평가하지 않는다. 설정과 실제 형식이 다르면 invalid다. 서버 수용 검증은 4단계 이후다.
- 자체 코드 기반 공원 장면 DemoParkScene을 사용한다. 원본 임상 그림을 복사하지 않았다. UI는 실제 그림·음성 수집과 Mock 분석을 구분한다.

## 2.5단계 실제 구조 — 2026-10-09

이 절의 음성 placeholder 설명은 당시 기록이다. 현재 입력 capability와 수집기는 위 3단계 절이 우선한다.

루트의 실제 구현은 `domain/screening_plan.dart`, `domain/models.dart`, 기존 controller/Mock 경계를 사용한다. 아래 권장 경로는 파일이 모두 구현됐다는 뜻이 아니다.

- `ScreeningPlan`은 `id`, 순서 있는 `steps`, `demoOnly`, `DelayProtocol`을 가진다. 기본 계획은 CDT→그림 설명→SFT이며 ChangeNotifier와 기본 Navigator를 유지한다.
- `ScreeningStep`은 `stepId`, `taskType`, `phase`, `protocolId`, 앞선 단계 ID 목록 `requires`를 가진다. 검사 종류 5개와 실행 단계 수는 별개다. 구조용 확장 계획은 지연 회상 학습→CDT→그림 설명→SFT→TMT-B→회상, 즉 검사 5개/단계 6개다. 임상적으로 확정한 순서가 아니다.
- `validateStructure`는 단계 ID, 선행 순서, 학습 없는 회상, 동일 검사의 protocol 불일치·중복 phase를 검증한다. `validateScreeningPlan`은 여기에 입력 화면의 지원 phase와 Mock 분석 capability를 확인한다. CDT는 실제 수집, 그림 설명/SFT는 명시적 placeholder이며 두 음성 검사의 실제 수집 capability는 아직 없다. TMT-B/회상은 입력·분석 모두 미지원이다.
- `ScreeningExecution`은 UI/분석 없는 메모리 구조 실행기다. controller는 실행 가능 검증 후에만 생성한다. 개발 테스트에서 확장 계획을 실행하는 것은 실제 입력 화면이나 Mock 분석 지원을 제공하지 않는다. 일반 사용자에게 확장 계획 선택 메뉴를 제공하지 않으며, controller에 이 계획을 직접 전달해도 시작·재시도가 차단된다.
- controller의 진행률·완료는 실행 단계 목록을 기준으로 한다. `TaskAttempt.steps`에는 단계별 `StepInput`을 넣고, 같은 검사의 학습·회상은 같은 attempt에 축적한다. 검사 마지막 단계가 끝나야 attempt가 completed가 된다. CDT 다시 그리기는 이전 attempt를 interrupted로 보존하고 새 attempt를 만든다. `buildInput`은 전체 단계 완료·입력 일치·검사당 완료 attempt 하나를 확인한 뒤 제출한다.
- `MonotonicClock`을 주입하며 실제 구현은 Stopwatch, 테스트는 fake clock이다. 실행기 생성 시 원점을 잡아 새 세션 경과시간은 0부터 시작한다. 학습 완료/회상 진입을 기록하고 두 시각의 차이가 실제 지연 간격이다. 회상 시작은 중복 호출로 갱신하지 않는다.
- `DelayProtocol`의 target/minimum/maximum은 기본값이 모두 null이다. 목표만으로 범위 이탈을 판정하지 않고 허용 범위가 있을 때만 nullable `outOfRange`를 계산한다. 테스트의 짧은 시간 값은 구조 검증용이며 임상 기준이 아니다. 입력 metadata에는 학습·회상 시각, 실제 간격과 flag를 함께 담을 수 있다.
- completed/interrupted/skipped/invalid는 입력 상태이며 분석 상태와 분리한다. 결과 화면은 `ScreeningResult.tasks`를 순회한다. `expected_task_types`의 누락 행은 점수·attempt ID가 없는 not_evaluated로 보완하고, 영역은 실제 succeeded supporting task가 있을 때만 evaluated를 유지한다.
- 세션·그림·단계 시각은 메모리 기반이다. 프로세스 종료 후 clock 원점/학습 상태를 복원하지 않는다. 실제 음성·TMT/회상 수집기, 서버, 모델, 임상 채점은 후속 단계다.

## 1. 기본 선택

기존 프로젝트 구조와 라이브러리가 있다면 유지한다. 없는 경우 Material 3, ChangeNotifier, 기본 Navigator로 시작한다. 기능 규모가 커지면 기존 구조를 근거로 Riverpod/go_router 등을 검토하되 초기 Mock 단계의 필수 조건으로 삼지 않는다.

SDK·플러그인 버전은 이 문서에 고정하지 않는다. Codex는 설치된 Flutter/Dart, pubspec.yaml, pubspec.lock을 먼저 확인한다. 네트워크·오디오·일시 파일 관련 패키지는 해당 단계에서 현재 공식 문서와 호환성을 확인한 뒤 추가한다.

Flutter 공식 가이드의 UI/data 분리와 Repository 경계를 적용하되, 작은 MVP에 불필요한 계층·코드 생성기를 추가하지 않는다.

## 2. 실제 경로와 후속 후보

```text
lib/
  main.dart
  app/app.dart
  app/copy.dart
  features/screening/domain/models.dart
  features/screening/domain/screening_plan.dart
  features/screening/domain/screening_module.dart
  features/screening/domain/cdt_input.dart
  features/screening/domain/audio_input.dart
  features/screening/domain/audio_ports.dart
  features/screening/data/mock_screening_module.dart
  features/screening/data/cdt_png_exporter.dart
  features/screening/data/platform_audio.dart
  features/screening/data/wav_validator.dart
  features/screening/presentation/screening_controller.dart
  features/screening/presentation/cdt_drawing_controller.dart
  features/screening/presentation/cdt_input_view.dart
  features/screening/presentation/audio_capture_controller.dart
  features/screening/presentation/audio_input_view.dart
  features/programs/program_repository.dart
assets/mock/screening_completed.json
assets/mock/screening_partial.json
assets/mock/screening_error.json
assets/mock/programs.json
test/
```

위 목록은 실제 파일이다. 홈·안내·결과·가이드라인·프로그램 목록 화면은 현재 app.dart에 있다. API adapter·앱 설정·프로그램 실행 화면과 backend/는 후속 단계 후보이며 아직 없다. 빈 계층을 미리 만들지 않고 필요한 파일만 추가한다. 기존 모델·경계를 재사용한다.

## 3. 책임 경계

- View: 화면, 사용자 입력, controller 상태 표시. 모델·네트워크 처리를 build에서 실행하지 않는다.
- ScreeningController: 세션, 현재 검사, 진행·중단·재시도 상태, 입력 유효성, 완료 조건. 결과 계산 자체는 module/repository에 위임한다.
- ScreeningModule: 검사 입력을 분석 요청으로 넘기고 결과를 반환하는 교체 가능한 경계. UI 위젯을 만들지 않는다.
- Repository: 세션·분석 job·프로그램·가이드라인에 대한 데이터 출처. 필요에 따라 작은 인터페이스로 시작한다.
- Input collector: canvas/recorder/timer를 소유하며 분석 모드와 무관하게 같은 입력을 만든다.
- Backend: ASR, 특징 추출, ViT/RF 등 추론, 결과 집계, 영역 매핑, LLM, 콘텐츠 API.

Mock과 API는 같은 분석 계약을 사용한다. 실제 collector를 구현한 2~3단계에서도 분석은 Mock일 수 있으므로 '입력 수집은 실제, 분석은 데모'를 화면에 구분해서 표시한다.

## 4. 인터페이스 의미

현재 domain/screening_module.dart의 실제 메서드 타입이다. 해당 파일은 models.dart를 import한다.

```dart
abstract class ScreeningModule {
  Future<String> submit(SessionInput input);
  Future<ScreeningResult> getStatus(String analysisId);
  Future<void> cancel(String analysisId);
}
```

`submit`은 analysisId를 반환한다. Mock은 결정적인 fixture를 고정된 짧은 지연 후 반환한다. API는 서버 job ID로 조회한다. 취소는 best effort이며 controller가 취소 후 도착한 응답을 무시한다. 필요하면 repository 안에서 polling을 감추되 UI에는 processing/succeeded/failed/partial/cancelled 상태를 전달한다.

무작위 정상/주의 결과는 사용하지 않는다. 테스트에 쓸 fixture 선택을 설정으로 주입한다. 실제 모드에서 네트워크 오류가 나면 실패 상태를 유지한다.

## 5. 핵심 모델

아래 표는 후속 서버 연동까지 포함한 개념 모델이다. 모두 같은 이름의 Dart 클래스/필드로 구현돼 있다는 뜻이 아니다. 현재 실제 계약은 models.dart, screening_plan.dart, cdt_input.dart, audio_input.dart와 API 문서의 로컬 serializer 절을 확인한다. HTTP 모드 설정과 서버 식별자는 후속 구현이다.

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

현재 SessionStage는 idle/collecting/processing/result/error/cancelled다. instruction은 Navigator 화면이고 입력 제출 상태는 collector에서 관리한다. 이를 새로운 세션 enum으로 중복 구현하지 않는다.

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

4단계의 AppConfig/HTTP adapter는 구현했다. ANALYSIS_MODE=mock|http는 연결 방식이고 HTTP 결과도 mock 출처다. API_BASE_URL은 origin이다. 실제 모델 모드/비밀키·배포 정책은 후속이다.

선택적 설정 예: `ANALYSIS_MODE=mock|http`, `API_BASE_URL`, `DEMO_PROTOCOL_ID`. 기본값은 mock이고 http 전환은 명시적이다. 잘못된 설정을 silent mock으로 바꾸지 않는다.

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

- `CdtProtocol`은 cdt_1110_v1(2026-11-23, 이전 demo_cdt_v1): 숫자와 '11시 10분' 바늘을 그리는 지시, 논리 canvas 320×320, export 640×640, 흰 배경·검은 선·논리 두께 3. 그리기 전 손가락 연습(원·직선, `motor_check.dart`)이 어려우면 떨림 보정(One Euro Filter) 후 1회 재시도, 다시 어려우면 `motor_check_failed`로 판정 보류(서버가 점수를 내지 않음). 연습 기준값은 개발용이며 임상 검증 전이다.
- `CdtDrawingController`가 attempt별 Stopwatch와 stroke를 소유한다. 화면에는 고정 논리 canvas를 FittedBox로 표시하므로 재빌드/화면 크기 변경에도 좌표계가 유지된다. down/move/up/cancel 좌표는 0~1이며 영역 밖 move/up은 가장자리로 제한한다. NaN/Infinity는 받지 않는다.
- 단일 pointer의 완료 획만 제출할 수 있다. 터치 점 하나도 실제 점으로 렌더링한다. cancel된 획은 원본 기록과 quality flag를 남기고 PNG·화면 그림에서는 제외한다. active pointer가 있는 동안 export를 시작하지 않는다.
- `CdtExporter`/`PngCdtExporter`는 위젯 캡처 대신 stroke snapshot으로 PNG를 만든다. 화면의 `CdtPainter`도 같은 `paintCdt` 함수를 쓴다. snapshot은 제출 시점에 고정되며 duration_ms는 해당 attempt 시작부터 제출까지의 monotonic 경과시간이다.
- `TaskAttempt.cdtInput`은 PNG bytes와 불변 `CdtDrawingSnapshot`을 함께 보유한다. 완료된 PNG는 원본 bytes를 앱 내 미리보기로 확인한다. 파일·원본 로그·외부 전송은 없다.
- 다시 그리기는 기존 attempt를 interrupted로 남기고 새 ID/collector/clock으로 시작한다. controller는 검사 진행 인덱스와 전체 attempt 이력을 분리하고 분석 모듈에는 완료된 최신 3개 attempt만 전달한다.
- export 동안 입력·중복 제출·다시 그리기를 잠근다. 실패하면 같은 그림을 유지하고 제출을 다시 허용한다. 이탈/배경 전환/dispose는 clock과 collector를 종료하고 늦은 export 결과를 무시한다.
