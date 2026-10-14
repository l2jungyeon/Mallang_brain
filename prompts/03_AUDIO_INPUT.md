# 3단계 — 그림 설명·의미 유창성 실제 녹음

진행 순서는 1 → 2 → 2.5 → **3** → 4 → 5 → 6 → 7입니다. 아래 블록을 사용하면 3단계 구현을 요청합니다. 이 프롬프트 작성 자체는 녹음 기능 구현 완료를 의미하지 않습니다.

현재 repository는 3단계 구현·자동 검증 기록이 있으므로 이 파일은 재현/보완용입니다. 기존 recorder/파일/재생 경계를 재사용하고 누락만 수정합니다. 현재 회귀 검증은 [00번](00_REVIEW_AND_VERIFY.md), 다음 새 개발은 [4단계](04_MOCK_HTTP.md)를 선택합니다. 실제 마이크·기기 확인은 피드백 전까지 미확인입니다.

```text
현재 말랑뇌 Flutter 프로젝트에 docs/04_ROADMAP.md의 3단계 — 그림 설명·의미 유창성 실제 녹음을 구현해줘. 계획만 제시하지 말고 코드 수정과 가능한 검증까지 완료해줘.

이미 녹음·재생·파일 검증이 구현돼 있으면 해당 코드와 테스트를 재사용하고 실제 누락/오류만 보완해줘. 플러그인을 다시 선택하거나 현재 유효한 입력을 placeholder로 되돌리지 마.

1. 실제 프로젝트와 이전 단계 확인

루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md를 먼저 읽어줘. 현재 controller/domain models/ScreeningPlan/ScreeningExecution/capability/Mock module/테스트와 pubspec.yaml·lock·Android 설정·실제 Flutter/Dart 버전을 확인해줘.

Progress에는 1단계 Mock, 2단계 CDT 실제 입력, 2.5단계 검사 확장 구조가 구현·자동 검증 완료로 기록돼 있지만 실제 코드를 확인하고 회귀 검증해줘. 사용자 emulator/실기기 수동 확인은 피드백이 없으면 계속 미확인이야. 문서의 API는 제안이며 서버 수용 형식이나 모델이 이미 구현됐다고 가정하지 마.

현재 프로젝트, ChangeNotifier와 기본 Navigator를 유지하고 최소 변경해줘. 프로젝트 재생성·환경 재설치·패키지 ID 변경은 하지 마.

2. 이번 범위와 기존 흐름 유지

기본 CDT→picture_description→semantic_fluency 계획에서 두 음성 placeholder를 실제 녹음 입력으로 바꿔줘. CDT stroke/PNG·미리보기, Mock partial/error·재시도, 결과·가이드라인·프로그램 목록은 유지해줘. 음성 단계에서는 '데모 완료'로 실제 수집을 우회할 수 없게 해줘.

ScreeningPlan/ScreeningStep 기반 순회와 검사당 입력 하나를 유지해줘. TMT-B·지연 회상은 이번에도 입력·분석 미지원이고 확장 계획은 시작 불가야. 서버/HTTP 업로드, ASR·전사, 단어 개수·유창성 점수, AI/LLM, 임상 판정, 로그인/DB, 실제 프로그램 게임은 추가하지 마.

3. recorder 경계와 형식 결정

설치된 SDK와 선택할 recorder 패키지의 현재 공식 문서·Android 지원·권한 동작·codec 지원을 확인한 뒤 필요한 최소 의존성만 추가해줘. 확인한 문서와 선택 근거를 보고하고 버전/메서드를 추측하지 마. 앱 상태와 플랫폼 녹음을 분리한 recorder interface/adapter를 만들고 테스트는 fake를 주입해줘.

repository에 실제 backend/OpenAPI나 확정된 음성 형식이 있으면 비교해줘. 없다면 docs/03_API_CONTRACT.md의 미확정 상태를 유지하면서 로컬 demo audio protocol의 형식·선택 근거·서버 협의 필요 항목을 명시해줘. 지원을 확인하지 않은 codec/sample rate/channels를 서버 승인 형식으로 선언하지 마. 설정값과 실제 파일 형식이 다른 경우를 처리해줘.

4. 녹음 상태·권한·파일 수명

준비→권한 확인/요청→녹음→정지→파일 검증→제출 준비→제출 상태를 명확히 관리해줘. 일반 거부와 영구 거부를 플랫폼에서 판별할 수 있는 범위 안에서 구분하고 재요청/설정 안내를 제공해줘. 반복 요청 루프를 만들지 마.

중복 시작/정지/제출, 시작·정지 중 늦은 응답, 빈 파일·누락 파일·사용 불가능한 duration/형식, recorder 오류, 재녹음, 화면 이탈·취소, 앱 inactive/background/detached와 dispose를 처리해줘. 권한 대화상자에 따른 lifecycle 변화와 진행 중 녹음의 중단을 구분해줘. 중단된 녹음을 자동으로 유효 완료 처리하지 마.

유효한 파일 검증을 마친 뒤 사용자가 제출해야 단계가 완료돼야 해. 재녹음은 새 attemptId로 만들고 이전 시도는 interrupted/invalid 등 실제 상태에 맞게 남겨줘. 잘못된 이전 파일이나 늦게 도착한 결과가 새 attempt/session에 붙지 않게 해줘.

원본 음성은 앱 전용 임시 파일만 사용해줘. 재녹음·취소·새 세션·dispose 시 삭제 정책과 비동기 cleanup을 정리하고, 제출된 파일은 현재 세션/Mock 처리에 필요한 동안 유지해줘. 삭제 실패를 민감한 경로/원본 로그 없이 처리하고 프로세스 강제 종료로 남은 임시 파일의 정리 범위도 문서화해줘. 앱 종료 후 세션 복원을 가정하지 마.

5. 자극과 demo protocol·monotonic 시간

그림 설명에는 사용 조건이 확인되지 않은 Cookie Theft 등 원본 검사 그림을 복사하지 마. 자체 제작한 간단한 데모 장면을 앱의 코드 기반 그림 등으로 제공하고 stimulusId/version/locale과 '자체 데모 자극 · 원본 임상 검사 아님'을 표시해줘. 이 자극에 실제 모델 검증이 있다고 가정하지 마.

SFT 범주와 제한 시간은 표시된 demo protocol 설정으로 분리해줘. 데모 값은 임상 규준으로 설명하지 마. 테스트/설정에서 시간을 바꿀 수 있어야 해. 녹음 시작 성공 시점부터 주입 가능한 monotonic clock으로 경과/남은 시간을 계산해줘. Timer tick 횟수나 DateTime 차이로 남은 시간을 누적하지 마.

시간 종료 시 정지는 한 번만 실행하고 수동 정지·배경 전환·취소와 경합해도 중복 호출/완료되지 않게 해줘. 시간 종료에 따른 정지 후에도 파일을 검증하고 사용자의 제출을 거쳐 완료해줘. 앱 background나 중단은 시간이 채워졌더라도 정상 완료로 처리하지 마.

6. 입력·분석 계약과 화면 표시

sessionId/planId/taskType/stepId/phase/attemptId/protocolId와 녹음 asset의 관계를 명확히 해줘. TaskAttempt와 SessionInput serializer에 음성 입력을 연결하되 기존 CDT 계약과 buildInput의 단계 검증을 유지해줘.

metadata에 locale, protocolId/version, codec/container, sampleRateHz, channels, durationMs, byteLength, 녹음 시작/정지의 monotonic 시각, stimulusId 또는 categoryId, qualityFlags를 기록해줘. 세션 경과시간과 녹음 시작 기준 시간을 구분하고 파일 재생 길이와 수집 경과시간의 출처를 명시해줘. 확인하지 못한 실제 값은 추정값으로 확정하지 마. interrupted/skipped/invalid/completed 입력 상태와 분석 결과 상태는 계속 분리해줘.

ScreeningModule.submit/getStatus/cancel 경계를 유지하고 검증된 입력을 기존 결정적인 Mock 분석으로 넘겨줘. 음성 내용을 읽어 점수나 전사를 만들지 마. 새 녹음 성공이 Mock 결과를 실제 분석으로 바꾸지 않게 해줘.

capability에는 그림 설명/SFT의 실제 입력 지원을 반영하고 placeholder 표시를 해제하되 분석 지원은 여전히 Mock임을 명확히 해줘. 홈·안내·분석 대기의 '음성 수집 안 함' 같은 이전 문구도 현재 동작에 맞춰 갱신해줘. 실제 녹음 수집과 '데모 결과 · 실제 분석 아님'을 UI에서 구분해줘. 미평가 영역·누락 결과를 0점/정상으로 바꾸지 마.

7. 테스트와 실행 검증

fake recorder와 fake monotonic clock으로 아래를 의미 있게 테스트해줘.
- 권한 허용/일반 거부/영구 거부와 지원되지 않는 권한 판별 처리.
- 준비·시작·정지·검증·제출 순서, 빈/누락 파일과 recorder 오류.
- 중복 탭, 재녹음의 새 attempt/이전 상태/파일 정리, 늦은 응답 무시.
- SFT tick 지연에도 정확한 남은 시간과 시간 종료/수동 정지/취소 경합에서 정지 한 번.
- 권한 요청 lifecycle, 진행 중 inactive/background, 이탈·dispose 시 유효 완료 차단.
- 새 세션 초기화, metadata 직렬화와 input/attempt/step 일치.
- CDT 수집·PNG export/미리보기, 기본 3개 흐름·Mock partial/error 재시도 회귀, 확장 계획 미지원 유지.

가능한 환경에서 dart format lib test, flutter analyze, flutter test를 실행하고 실패를 수정해줘. 이번에 플러그인/Android/build 변경이 있으면 flutter build apk --debug도 확인해줘. fake 테스트와 APK 빌드가 실제 마이크 확인을 대신한다고 보고하지 마.

8. 문서 갱신과 수동 확인 보고

Progress.md와 docs/04_ROADMAP.md의 3단계에 실제 구현·자동 검증·수동 확인 상태를 반영해줘. docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/05_DECISIONS_AND_CHECKS.md와 README.md도 실제 녹음 경계·형식·임시 파일·제약에 맞춰 갱신해줘. 구현되지 않은 서버/모델이나 실행하지 않은 검증을 완료로 기록하지 마.

완료 후 변경 파일·설계 결정·공식 문서 근거·실제 실행한 검증·실행 불가 원인을 간결히 보고해줘. emulator/실기기에서 권한 허용/거부, 그림 설명 녹음, 재녹음, SFT 시간 종료, 배경 전환/중단, 임시 파일 재생·형식·길이 확인, Mock 결과 흐름을 확인할 순서를 제공해줘. 파일 확인은 사용자 데이터가 아닌 본인의 짧은 개발 데모로 하고 원본 audio/전사/그림/비밀키를 로그나 Git에 넣지 마.

사용자 emulator/실기기 확인은 실제 피드백 전까지 미확인으로 남겨줘. 남은 서버 형식 협의, 기기별 녹음/codec, 한국어 모델 검증 제약을 정확히 구분해줘.

추가 구현 기준

- 파일 소유권을 녹음 화면과 세션으로 구분해줘.
  제출 전 파일은 녹음 controller가 관리하고,
  제출 성공 후에는 세션이 소유하도록 이전해줘.
  정상적인 다음 화면 이동이나 녹음 화면 dispose가
  제출된 파일을 삭제하지 않게 해줘.
  세션 종료·취소·새 세션 시작 시 세션 소유 파일을 정리해줘.

- 녹음 정지와 파일 검증 후, 제출 전에 사용자가
  '녹음 확인'으로 재생·정지할 수 있게 해줘.
  재생 중 재녹음·제출·화면 이탈 시 재생을 정리해줘.
  재생은 입력 확인용이며 전사나 분석으로 취급하지 마.

- 그림 설명은 demo protocol에서 수동 정지를 기본으로 하고,
  무제한 녹음을 막기 위한 최대 녹음 시간도 설정 가능하게 해줘.
  최대 시간은 개발용 자원 제한이며 임상 검사 기준이 아니라고
  문서화해줘. 최대 시간 도달 시 파일 검증과 사용자 제출을 거쳐줘.

- 오디오 metadata는 요청한 설정값, recorder가 보고한 값,
  파일에서 실제 확인한 값을 구분해줘.
  확인할 수 없는 실제 codec/sample rate/channels/duration은
  nullable 값과 확인 상태로 표현하고 설정값으로 위장하지 마.
  이번 로컬 데모의 입력 유효성 기준을 문서화하고,
  실제 서버 수용 검증은 후속 API 연동 단계에서 수행한다고 명시해줘.
```
