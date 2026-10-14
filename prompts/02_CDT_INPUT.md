# 2단계 — CDT 실제 입력

현재는 구현된 단계의 재현/보완용입니다. 상태는 [Progress](../Progress.md)를 확인합니다. 이후 단계의 실제 음성 입력과 확장 구조를 placeholder로 되돌리지 않습니다.

```text
말랑뇌 만들기의 기존 Mock 흐름을 유지하면서 docs/04_ROADMAP.md의 2단계 CDT 범위만 구현·보완해줘.

루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md를 읽어줘. 실제 controller/domain/collector/Mock/테스트, pubspec.yaml·lock·Android 설정·Flutter/Dart 버전을 확인해줘. 이미 구현된 부분은 재사용하고 이후 단계의 실제 음성·가변 계획을 되돌리지 마. 프로젝트나 환경을 재생성하지 마.

CDT placeholder가 남아 있으면 실제 그리기 화면으로 교체해줘. pointer down/move/up/cancel을 stroke 단위로 기록하고 0~1 좌표·attempt 시작 기준 monotonic elapsedMs·canvas/export 크기·전체 수행 시간을 보존해줘. 완성 PNG와 stroke JSON은 같은 attempt에 속하게 만들어줘. 빈 입력·미완료 획 제출을 차단하고 다시 그리기는 새 attempt로 처리해줘. 이탈·취소·export 실패·중복 제출·늦은 export 결과를 처리해줘.

지시 시간과 채점 protocol은 임상 기준으로 임의 확정하지 말고 표시된 demo protocol 설정을 사용해줘. 입력은 실제 수집, 분석은 기존 Mock으로 구분하고 제출 PNG 미리보기를 제공해줘. 이번 작업에서 새 음성·서버·모델 기능을 추가하지 마.

수집·상태·PNG 디코딩/픽셀·흐름 회귀 테스트와 가능한 dart format lib test, flutter analyze, flutter test를 수행해줘. Android/build 변경이 있으면 debug APK도 확인해줘. 실행 불가 원인은 정확히 기록해줘.

Progress와 로드맵, 설계·계약·검증 문서를 실제 변경에 맞춰 갱신해줘. 변경 파일·검증·합성 PNG 확인 방법·emulator 수동 순서·제약을 보고해줘. 수동 확인은 실제 피드백 전까지 미확인으로 유지하고 구현·검증까지 완료해줘.
```
