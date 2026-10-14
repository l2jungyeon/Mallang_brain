# 첫 Codex 프롬프트

초기 1단계 재현용입니다. 현재 루트에는 지침·문서·코드가 있고 3단계까지 구현돼 있으므로 원본 복사나 초기 구현을 다시 수행하지 않습니다. 현재 작업 선택은 [후속 안내](02_NEXT_STEPS.md)를 따릅니다. 재사용 시 구현된 입력과 후속 구조를 보존하고 누락만 보완합니다.

```text
현재 Flutter Android 프로젝트를 '말랑뇌 만들기' 앱의 첫 개발 단계로 구현해줘.

현재 코드에 이미 완료된 단계가 있으면 그대로 재사용하고 실제 그림·음성 입력이나 검사 확장 구조를 placeholder로 되돌리지 마. 이번 요청은 초기 누락 보완 범위로 한정해줘.

현재 내가 완료한 것은 Flutter 설치, 기본 counter 앱 실행, Android emulator 연결이야. 환경을 다시 설치하거나 프로젝트를 새로 만들지 말고 현재 프로젝트를 사용해줘. 발표 자료에는 app shell 구현 현황이 나오지만, 실제 코드가 있는지는 먼저 확인해줘.

먼저 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md를 읽어줘. 이 파일들은 요구사항과 제안 설계이며 실제 모델·백엔드가 이미 존재한다는 뜻이 아니야.

pubspec.yaml, lib/, test/, Android 설정, Flutter/Dart 버전과 사용 중인 상태 관리·라우팅을 확인해줘. 기존 Home, ScreeningTaskType, ScreeningResult, ScreeningModule, MockScreeningModule 등이 있으면 계약을 확인한 뒤 재사용해줘. 없다면 필요한 최소 구조만 만들어줘. counter 코드에 작성한 부분이 있다면 살펴보고 앱 진입점을 교체해줘.

이번 작업은 docs/04_ROADMAP.md의 1단계만 수행해줘.
- 한국어 Material 홈, 선별검사 안내, 검사 시작.
- CDT → 그림 설명 → 의미 유창성 순서의 placeholder 검사 화면. 각 화면에 안내와 명확한 데모 완료 버튼을 둬.
- 세션과 현재 검사 상태를 관리하는 controller, 교체 가능한 screening 분석 인터페이스, 결정적인 Mock 구현.
- 분석 대기 → 검사별 상태와 영역별 결과 → 가이드라인 → 프로그램 목록.
- 결과에 '데모 결과 · 실제 분석 아님'을 항상 표시해줘. 수행하지 않은 지연 회상·처리속도·주의 영역은 미평가로 표시해줘.
- 새 검사 시작 시 초기화, 중복 탭 방지, 중단·뒤로가기, Mock partial/error와 재시도 처리.
- fixture와 UI 표시 문구를 분리하고, 실제 API 구현으로 교체 가능한 경계를 유지해줘.

기존 구조가 없으면 ChangeNotifier와 기본 Navigator로 시작해줘. 이번 단계에는 FastAPI 서버, 실제 API, 마이크 녹음, 실제 canvas/이미지 export, AI 모델, LLM, 로그인, DB, TMT-B/지연 회상, 실제 프로그램 게임을 구현하지 않아도 돼. 사용자 점수나 임상 임계값을 invent하지 말아줘.

실제 코드를 수정하고 필요한 상태·파싱·화면 흐름 테스트를 작성해줘. 가능한 환경에서 dart format, flutter analyze, flutter test를 실행하고 실패하면 원인을 고쳐줘. 환경 때문에 실행할 수 없으면 정확히 표시해줘. 실제 사용자 emulator 확인은 내가 확인하기 전 완료됐다고 기록하지 말아줘.

작업 완료 후 변경 파일, 구현된 화면 흐름, 검증 결과, 내가 emulator에서 확인할 순서, 다음 단계에서 구현할 부분을 간결하게 알려줘. docs/04_ROADMAP.md에 실제 완료·미확인 상태를 반영해줘. 계획만 제시하고 멈추지 말고 이 첫 단계 구현까지 완료해줘.
```
