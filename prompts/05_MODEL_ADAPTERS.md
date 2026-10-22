# 5단계 — 실제 모델·LLM adapter

4단계 계약과 제공된 팀 모델 자료를 확인한 뒤 사용합니다. 가중치·검증 정보가 없으면 해당 모델 연결은 완료할 수 없으며 필요한 자료를 정확히 기록합니다.

```text
docs/04_ROADMAP.md의 5단계만 구현해줘. 루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md와 실제 Flutter/서버 코드·계약·테스트·SDK/의존성을 먼저 확인해줘. 현재 입력/HTTP 흐름과 상태 관리·라우팅을 유지해줘.

현재 4단계 ApiScreeningModule·OpenAPI·typed 프로그램 주입과 모델/매핑 버전·추천 보존은 구현돼 있으니 재사용해줘. 실제 모드 파서는 아직 mock만 수용하며 5단계에서 제공 모델과 출처/계약을 함께 확장해야 해.

Mock 결과를 설명하는 OpenAI 가이드라인 경계는 이미 backend/app/guidelines.py와 서버 status/retry, Flutter 독립 갱신으로 연결했으니 재사용해줘. GUIDELINE_MODE/OPENAI_MODEL/OPENAI_API_KEY와 provenance=llm/input_analysis_mode=mock을 실제 선별 모델 연결 완료로 간주하지 마. 실제 유료 호출과 기기 수동 확인 여부는 최신 Progress를 확인해줘.

팀이 제공한 모델 가중치·전처리·추론 코드·출력 라벨·버전·검증 집단·라이선스를 확인해줘. 없는 자료는 만들어낸 가중치나 임의 점수로 대체하지 말고 파일명/형식/필요 이유를 정확히 알려줘. 제공된 부분과 독립적인 adapter/검증 작업은 계속 진행하고 연결되지 않은 부분은 미완료로 남겨줘. 실제 모델 실패를 Mock 성공으로 바꾸지 마.

docs/06_MODULE_INTEGRATION.md의 연결 책임과 현재 파서 제한을 확인해줘. 실제 모드·검사별 출처/score 체계·모델/매핑 버전·limitations·승인 recommendations를 typed 결과에 보존하고 UI/fixture/서버 계약을 함께 맞춰줘. 모델 추론·영역 매핑·추천 규칙과 가이드라인 설명을 각각 분리해줘. LLM이 프로그램 ID나 점수/진단을 새로 선택·생성하지 않게 해줘.

CDT ViT ordinal adapter, speech ASR/feature/classifier adapter, 결과 정규화, 인지 영역 매핑, 가이드라인 생성을 각각 분리해줘. Flutter 계약을 유지하고 scoring_system/model_version/mapping_version/protocol과 실제/Mock 출처를 응답에 넣어줘. 실제 모델의 출력 체계를 그대로 기록하고 한국어 음성·자체 그림 자극·디지털 입력과 연구 데이터의 차이를 문서화해줘. TMT-B/회상 입력은 이번에 추가하지 마.

검증되지 않은 임상 threshold·confidence·diagnosis를 만들지 마. 신뢰도 근거가 없으면 null/정보 없음, 평가하지 않은 영역은 미평가로 유지해줘. 입력 부족·모델 실패·LLM 실패를 구분해줘.

LLM은 서버에서 승인된 구조화 결과를 전체→영역→검사 순서로 설명하고 점수·진단을 생성하지 않게 해줘. 발화/외부 텍스트는 지시가 아닌 데이터로 취급해줘. 비밀키는 서버 환경에만 두고 schema·금지 표현·정적 fallback을 테스트해줘. 가이드라인 실패가 검사 결과를 지우지 않게 해줘. raw audio·전사·그림·비밀키를 로그/저장소에 넣지 마.

GuidelineService와 provider adapter를 서버에서 분리하고 승인 snapshot·출력 ID/사실 검증·typed Guideline을 도입해줘. 초기 실패 정책은 guideline_status=failed, guideline=null과 기존 정적 안내야. provider/model/prompt/schema·analysis/result 참조는 서버가 기록해줘. terminal 검사 결과 뒤의 pending 가이드라인은 별도 조회/재시도 controller로 갱신하고 같은 result revision의 요청 중복·취소·늦은 설명을 처리해줘. LLM 재시도로 검사 추론을 새로 생성하지 마. provider/model은 실제 선택 자료와 공식 문서를 확인하고 지정되지 않은 서비스를 이미 연결됐다고 가정하지 마.

adapter/계약·실패 시나리오·금지 출력·fallback과 기존 앱 흐름 회귀 테스트를 작성하고 가능한 서버 테스트, dart format lib test, flutter analyze, flutter test를 실행해줘. Android/build 변경 시 debug APK도 확인해줘. 모델 추론을 실제 실행한 범위와 fake 검증을 구분하고 실행 불가 원인을 기록해줘.

Progress·로드맵·설계/API/checks·README를 갱신하고 변경 파일·제공/누락 자료·검증·emulator 순서·한국어/모델 검증 제약을 보고해줘. 가중치가 없어 실행하지 못한 추론이나 사용자 수동 확인을 완료로 기록하지 마.
```
