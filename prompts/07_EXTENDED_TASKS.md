# 7단계 — TMT-B·지연 회상 실제 입력

현재 앱은 5개 검사/6개 demo 단계로 보이지만 TMT-B와 학습/회상은 준비 화면입니다. 기존 구조용 차단 계획과 명시적인 placeholder runtime을 구분하고, 이번 단계에서 실제 입력으로 교체합니다. 임상 protocol과 입력·분석 capability는 별도로 확인합니다.

```text
docs/04_ROADMAP.md의 7단계 준비 상태를 확인하고 TMT-B·지연 회상 범위를 구현해줘. 루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md와 실제 plan/step/phase·ScreeningExecution·DelayProtocol/Timing·capability·controller/domain·입력·분석 adapter·fixture/파서·테스트·SDK/의존성을 읽어줘.

팀 확정 TMT-B/회상 protocol이 있으면 사용하고 없으면 명확히 표시한 demo protocol로만 구현해줘. 단어·학습 횟수·지연 시간/허용 범위·배열·채점/임상 기준을 임의로 확정하지 마. 기존 구조를 재사용하고 controller를 복제하지 마. CDT·실제 음성·분석·결과·프로그램 흐름을 유지해줘.

docs/06_MODULE_INTEGRATION.md의 모드별 capability와 모델/설명/활동 성적 분리를 확인해줘. app.dart의 CDT·AudioInputView·PlaceholderScreeningInput 분기와 PlaceholderScreeningModule을 확인하고 준비 단계를 실제 collector/phase 화면으로 교체해줘. HTTP는 현재 3종만 업로드하므로 서버/계약/fixture/파서를 함께 확장해야 해. enum이나 capability만 켜거나 기존 adapter가 수집된 새 입력까지 버리게 두지 마. 통합 결과·OpenAI 설명·연속 프로그램은 유지해줘.

기본 3개/확장 5개 검사 계획을 설정으로 선택하게 해줘. 실행 단계 수는 검사 수와 다르며 진행률·완료는 steps 기준이야. 지연 회상은 학습→중간 과제→회상 순서로 구성하고 학습/회상 데이터를 하나의 attempt/input/result로 묶어줘. session/step/phase/attempt/protocol/asset 일치를 유지해줘.

학습 완료·회상 시작·실제 지연 간격은 기존 주입 가능한 monotonic clock으로 기록해줘. 선행 학습 없이 회상을 차단하고 중복 진입으로 시각을 갱신하지 마. 허용 범위가 설정돼 있을 때만 이탈 quality flag를 계산해줘. 재시도·중단과 프로세스 종료를 다루고 앱 종료 후 세션/clock 복원을 가정하지 마.

TMT-B 배열·선택 순서·오류·완료 시간·중단·장치 metadata를 기록해줘. 한국어/디지털 자극의 demo 출처와 protocol을 표시해줘. 스마트폰 입력과 ADNI 연구 변수를 동일하게 취급하지 마. 사용자 반응을 점수/정상으로 추정하지 마.

입력 구현과 분석 지원을 분리해서 capability를 갱신해줘. 실제 분석 adapter가 없으면 미지원으로 유지하거나 명시적인 확장 demo fixture 범위만 별도로 지원해줘. 실제 입력을 수행하지 않은 단계의 자동 완료/Mock 성공은 금지야. 확장 계획은 선택한 입력·분석 모드에서 필요한 모든 capability가 지원될 때만 시작하게 해줘. 실제 모델 연결 여부와 Mock 출처를 UI/문서에서 구분해줘.

결과 목록·expected_task_types·미평가 영역·프로그램 mapping과 필요한 serializer/fixture/parser/서버 계약을 함께 맞춰줘. 누락은 미평가/null이고 실행 단계 수만큼 결과를 중복 만들지 마. protocol에 근거 없는 영역 정상 판정·임상 score를 생성하지 마.

상태 순서·학습 없는 회상 차단·fake clock 실제 간격/범위·검사/단계 수 차이·TMT 오류·중복 완료·중단·새 세션·늦은 응답·capability와 기존 입력/결과 회귀를 테스트해줘. 가능한 dart format lib test, flutter analyze, flutter test와 관련 서버 테스트를 수행하고 Android/build 변경 시 debug APK도 확인해줘. 실패를 고치고 실행 불가 원인을 기록해줘.

Progress·로드맵·architecture/API/checks·README를 갱신하고 변경 파일·설계·검증·3개/5개 emulator 확인 순서·한국어/디지털 입력 및 모델 검증 제약을 보고해줘. 5개 구조 준비와 5개 실제 수행 가능, 실제 분석 가능을 별도로 기록하고 수동 확인은 피드백 전까지 미확인으로 유지해줘.
```
