# 4단계 — FastAPI Mock HTTP 연결

현재는 구현된 4단계의 재현/보완용입니다. 기존 backend/app·OpenAPI·adapter를 재사용하고 누락만 수정합니다. 채팅에서 추가한 5개 demo runtime·통합 결과·연속 프로그램·선택적 OpenAI 설명을 유지합니다. [Progress](../Progress.md)와 [최신 수동 체크리스트](../docs/05_DECISIONS_AND_CHECKS.md)를 우선하며 실제 선별 모델/기기 확인은 완료로 가정하지 않습니다.

```text
말랑뇌 Flutter 프로젝트에 docs/04_ROADMAP.md의 4단계만 구현해줘. 코드 수정과 가능한 검증까지 완료해줘.

1. 실제 상태와 계약 확인

루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md를 읽어줘. 현재 ScreeningPlan/Execution/capability, controller, TaskAttempt/SessionInput serializer, CDT/audio capture, ScreeningModule.submit/getStatus/cancel, Mock fixture·파서·ProgramRepository·테스트를 확인해줘. SDK·pubspec/lock·Android 설정과 기존 FastAPI 소스/OpenAPI 존재를 실제로 확인해줘.

서버가 있으면 API 문서와 비교하고 없으면 backend/에 최소 FastAPI Mock 서버를 만들어줘. 문서는 제안이며 이미 구현된 서버나 확정 음성 형식을 가정하지 마. Python/패키지 환경은 확인한 공식 문서와 재현 가능한 의존성 설정을 사용하고 비밀키나 실제 모델은 추가하지 마.

docs/06_MODULE_INTEGRATION.md와 현재 typed serializer/파서·추천/버전 보존·Repository 주입을 재사용해줘. HTTP 보완을 이유로 기존 OpenAI 설명과 프로그램 실행을 제거하거나 중복 구현하지 마. 실제 선별 모델로 범위를 넓히지 마.

2. 기존 입력 흐름 유지

현재 ChangeNotifier·Navigator, 학습 준비→CDT→그림 설명→SFT→TMT-B 준비→회상 준비의 demo runtime과 결과·가이드라인 통합→연속 프로그램 흐름을 유지해줘. 실제 입력 3종과 수집/재시도/lifecycle을 보존하고 placeholder adapter로 미평가 2종을 구분해줘. 기본 3종 계획과 구조용 미지원 계획의 차단도 테스트에서 유지해줘. 실제 TMT-B/회상 입력은 이번 범위 밖이야.

submit/getStatus/cancel에 HTTP adapter를 연결해줘. ANALYSIS_MODE와 API_BASE_URL 설정을 추가하고 잘못된 값은 명시적인 오류로 처리해줘. 로컬 Mock 선택과 HTTP 연결 선택, 서버 응답의 분석 출처를 구분해줘. HTTP 연결이 실제 모델 분석을 뜻하지 않으며 서버 fixture 결과도 analysis_mode/provenance와 '데모 결과 · 실제 분석 아님'을 유지해줘. 현재 파서 지원과 설정 이름의 의미를 문서화하고 네트워크 실패를 로컬 Mock 성공으로 대체하지 마.

3. HTTP 범위와 입력 자산

health, session/attempt 생성, image+strokes 또는 audio multipart 업로드, analysis 생성·상태 조회·취소, program 조회를 구현해줘. 결과는 기존 결정적인 fixture를 계약에 맞춰 사용하고 정상/partial/error 및 guideline 실패를 구분해줘. LLM 호출·ASR·단어 채점·임상 모델은 범위 밖이야.

업로드 동의 없이는 bytes를 전송하지 마. local session/attempt와 server session/attempt/asset ID 매핑, planId/taskType/stepId/phase/protocol 관계를 검증해줘. CDT의 PNG와 stroke JSON은 같은 attempt여야 하고 audio는 completed 입력의 검증된 파일이어야 해. 앱 임시 path를 서버 asset ID로 사용하지 마.

요청/recorder 보고/파일 확인 metadata와 미확인 null 값을 유지해줘. 실제 파일/container/rate/channels/길이·크기와 metadata 일치를 서버에서도 검증해줘. 이번 서버가 수용하는 WAV/PNG/stroke 형식·상한은 개발 계약으로 명시하고 OpenAPI·serializer·fixture·테스트·문서를 함께 맞춰줘. 임상 입력 품질이나 모델 승인 형식으로 설명하지 마.

음성 파일의 제출 전 collector/제출 후 세션 소유권을 유지해줘. 업로드·취소·재시도 중 파일이 먼저 삭제되거나 이전 세션 파일이 새 요청에 붙지 않게 처리해줘. 삭제와 비동기 업로드의 경합 정책을 테스트하고 서버 임시 자산의 삭제·보관 범위를 명시해줘. 프로세스 종료 후 세션/job 복원은 이번에 가정하지 마.

4. 실패·중복·취소

생성 요청의 Idempotency-Key를 같은 시도 재전송에 재사용해줘. 같은 key/같은 payload는 동일 리소스, 같은 key/다른 payload는 충돌로 처리하고 동시 중복 요청도 테스트해줘. 분석 생성 응답이 timeout으로 유실돼도 같은 key로 ID를 회수하고 기존 job을 다시 조회해 중복 생성하지 마.

연결/업로드/분석 timeout, retryable과 non-retryable 오류, 취소 후 늦은 응답, 새 세션·dispose, partial/failure·guideline 실패를 처리해줘. timeout은 서버 실패 확정이 아니며 analysis ID를 유지해 재조회해줘. 입력 상태와 분석 상태를 분리하고 누락 결과는 미평가/null이지 0점·정상이 아니야.

5. Android·검증·보고

INTERNET 권한과 Android emulator의 호스트 접근을 확인하고 개발 HTTP 예외는 debug에 한정해줘. release에 넓은 cleartext 예외를 적용하지 마. 실기기 주소·서버 bind·방화벽과 로컬 개발의 인증/HTTPS/보관 제한을 문서화해줘. 로컬 합성 fixture만으로 테스트하고 raw audio·전사문·그림·민감한 path·비밀키를 로그/Git에 넣지 마.

양쪽 serializer/fixture/OpenAPI 계약 테스트와 앱 HTTP fake·서버 API 테스트를 작성해줘. 동의·자산 불일치·idempotency·응답 유실·취소·partial/error/guideline 실패와 기존 CDT/audio/화면 회귀를 검증해줘. 가능한 dart format lib test, flutter analyze, flutter test, flutter build apk --debug와 서버 테스트를 실행하고 실패를 고쳐줘. 실행 불가 항목은 원인을 정확히 기록해줘.

README·Progress·로드맵·architecture/API/checks를 실제 구현과 검증에 맞춰 갱신해줘. 앱/서버 실행 명령·설정·emulator 확인 순서·변경 파일·검증·배포 제한을 보고해줘. 수동 확인은 사용자 피드백 전까지 미확인이며 HTTP 연결 성공을 실제 모델 성공으로 기록하지 마.
```
