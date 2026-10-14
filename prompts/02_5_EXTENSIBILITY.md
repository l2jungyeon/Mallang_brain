# 2.5단계 후속 프롬프트 — 검사 확장 구조 준비

2단계 자동 검증 상태와 사용자 수동 확인 여부를 실제 repository에서 확인한 뒤 사용합니다. 3~7단계 번호는 유지합니다.

현재는 구현된 2.5단계의 재현/보완용입니다. 이미 추가된 3단계 음성 입력을 보존합니다. 현재 작업 선택은 [후속 안내](02_NEXT_STEPS.md)를 따릅니다.

```text
말랑뇌 Flutter 프로젝트에 docs/04_ROADMAP.md의 2.5단계만 구현해줘.
현재 이미 구현된 계획·단계·capability는 재사용하고 누락/오류만 보완해줘. 이후 단계의 실제 음성 입력을 placeholder로 되돌리지 마.
루트 AGENTS.md, README.md, docs/, Progress.md와 controller/domain/Mock/테스트를 읽고 codex_devkit보다 실제 코드를 우선해줘. 프로젝트 재생성·상태 관리 교체·음성·서버·모델·TMT/회상 화면·임상 채점은 범위 밖이야.

2.5단계 당시 기본은 CDT 실제 입력→그림 설명 placeholder→SFT placeholder→Mock 결과·가이드라인·프로그램이야. 현재 음성 입력이 이미 실제 수집기로 교체돼 있으면 그대로 유지해줘. 검사 순서/개수/진행률/완료의 고정값을 찾고 가변 구조를 재사용해 최소 변경해줘.

ScreeningPlan/ScreeningStep으로 검사 종류와 실행 단계를 분리해줘. 5종 clock_drawing/picture_description/semantic_fluency/trail_making_b/delayed_recall과 stepId/taskType/phase/protocolId/선행 조건을 표현해줘. 기본은 3개 검사/3단계, 확장 구조용 demo 계획은 학습→CDT→그림 설명→SFT→TMT-B→회상의 5개 검사/6단계야. 임상 순서로 확정하지 마.

입력 화면 지원 phase와 분석 capability를 검증하고 미구현 계획은 일반 시작·재시도를 차단해줘. 미구현 검사를 자동 완료하거나 Mock 성공으로 숨기지 마. 개발 조회·순수 구조 테스트만 허용해줘.

sessionId/planId/taskType/attemptId/protocolId/stepId/phase 관계를 명확히 해줘. 학습·회상 기록을 하나의 검사 attempt/input/result로 묶고 CDT redraw는 새 attempt와 중단 이력으로 처리해줘. 입력 completed/interrupted/skipped/invalid와 분석 상태를 분리하고 submit/getStatus/cancel을 유지해줘.

주입 가능한 monotonic clock으로 세션 경과시간, 학습 완료·회상 시작·실제 지연 간격을 기록해줘. 학습 없는 회상을 차단하고 중복 시작이 시각을 바꾸지 않게 해줘. 목표/허용 범위는 protocol에 두고 임상 값을 만들지 마. 허용 범위가 있을 때만 범위 이탈을 판단하고 프로세스 종료 후 복원은 가정하지 마.

가변 결과 목록에서 누락은 미평가/null로 유지하고 단계만큼 결과를 중복 생성하지 마. 계약 변경은 serializer/parser/fixture/문서를 함께 맞추고 서버 구현을 가정하지 마.

CDT 수집·PNG export/미리보기와 화면 회귀, 가변 순서·진행률·완료, 검사 수와 단계 수 차이, capability 차단, 학습 선행 조건과 fake clock, 중복 완료·초기화·중단·늦은 응답, 확장 결과·누락 표시를 테스트해줘. format/analyze/test를 실행하고 실패를 고쳐줘. Android/build 변경 시 debug APK도 확인해줘.

로드맵에 2와3 사이의 2.5단계, architecture/API/checks, Progress/README/후속 프롬프트를 갱신해줘. 실제 검증만 완료로 기록하고 emulator 수동 확인은 사용자 피드백 전까지 미확인으로 남겨줘. 구현·검증까지 완료하고 변경 파일·설계·검증·수동 확인 순서·제약과 5개 구조 준비/실제 수행 가능의 차이를 보고해줘.
```
