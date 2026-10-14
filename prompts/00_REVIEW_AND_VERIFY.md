# 현재 상태 확인·회귀 검증

구현된 단계를 다시 만들지 않고 현재 상태와 검증 증거를 확인할 때 사용합니다. 사용자 수동 결과는 아래 요청 뒤에 텍스트로 추가합니다. 원본 입력·전사문·비밀키는 첨부하지 않습니다.

```text
현재 말랑뇌 Flutter 프로젝트의 구현 상태와 회귀 검증을 확인해줘. 이번 요청은 다음 단계의 새 기능 구현이 아니야.

루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, Progress.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md를 읽고 실제 코드·테스트·SDK·pubspec/lock·Android 설정과 비교해줘. 과거 검증 날짜와 현재 실행 결과를 구분하고 서버/모델이 존재한다고 가정하지 마.

기본 3개 검사 계획, CDT stroke/PNG와 미리보기, PD/SFT 실제 녹음·재생·제출·파일 소유권, Mock partial/error 재시도, 결과·가이드라인·프로그램 목록, 5개 계획 capability 차단을 확인해줘. 기존 구조를 유지하며 회귀 오류가 확인되면 최소 수정해줘.

가능한 dart format lib test, flutter analyze, flutter test를 실행하고 실패 원인을 고쳐줘. 플러그인/Android/build 변경이 있으면 debug APK도 확인해줘. 환경 때문에 실행할 수 없는 항목과 사용자 수동 확인은 별도로 기록해줘. fake 테스트와 빌드는 실제 마이크·스피커 확인을 대신하지 않아.

내 수동 피드백만 확인된 범위로 반영하고 나머지는 미확인으로 유지해줘. 기기 연결/설치만으로 전체 확인을 완료 처리하지 마. docs/05_DECISIONS_AND_CHECKS.md의 최신 수동 확인 순서와 파일 확인 방법을 안내해줘. 프로세스 종료 후 세션 복원을 가정하지 마.

Progress와 로드맵의 상태·검증 날짜를 실제 증거에 맞춰 갱신하고 변경 파일·실행한 검증·제약·다음 단계 준비 사항을 보고해줘. 프로젝트/환경을 재생성하거나 새 개발 단계로 범위를 넓히지 마.

사용자 수동 확인 피드백: 제공 없음 (있으면 기기/앱 버전, 확인한 동작, 결과로 바꿔 적기)
```
