# 6단계 — 통합 결과와 연속 인지 건강 프로그램

사용자 요청으로 결과·가이드라인 통합 화면과 7유형/13개 데모 연속 활동을 구현했습니다. 아래는 현재 흐름 검증·보완용 요청입니다.

```text
루트 AGENTS.md, README.md, Progress.md, docs/02_ARCHITECTURE.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, docs/06_MODULE_INTEGRATION.md와 현재 코드를 읽고 통합 결과·연속 프로그램 흐름을 검증하고 필요한 부분을 보완해줘.

검사 결과와 GuidelineContent를 같은 화면에서 보여주고 홈/결과에서 ProgramJourneyScreen으로 연결하는 흐름을 유지해줘. 영역별 목록 선택을 필수로 만들지 말고 시작!→활동 순서→완료로 이어줘. program_content.dart, ProgramJourneyPlan, ProgramJourneyController와 주입형 ProgramRepository를 재사용해줘.

cognitive_quizzes_7_domains/demo/README_ko.md와 quiz.js의 자체 한국어 콘텐츠를 참고해줘. 현재 Flutter 변형은 13개 활동이며 기억은 동시 제시/사용자 준비, 반응은 고정 demo 대기다. 원본 폴더와 영어 문항 전체를 복사하거나 clinical protocol로 간주하지 마. 콘텐츠 버전·출처·지원 종류와 검수 상태를 보존해줘.

승인된 추천 ID와 카탈로그 영역을 확인하고 데모 추천 순서를 유지해줘. 미평가를 정상/저하로 바꾸거나 임의의 임상 threshold·난이도 점수를 만들지 마. 현재 분석은 Mock임을 표시해줘. 응답/monotonic 시간/회차 summary는 screening result와 분리하고 서버에 raw 입력을 로그/저장하지 마.

중복 응답·늦은 버튼·새 회차 초기화·기억 학습 없는 회상·반응 조기 탭/timeout·background·뒤로가기/취소·dispose·목록 실패/재시도·큰 글씨를 검증해줘. 가능한 format/analyze/test를 실행하고 필요한 build를 확인해줘. 검증 문서와 실제 상태를 갱신하고 수동 확인은 사용자 피드백 전까지 미확인으로 유지해줘.
```
