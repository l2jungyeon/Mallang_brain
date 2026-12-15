# 말랑뇌 만들기 — 개발 계획 안내

[현재 개발 현황과 검증 결과](../../Progress.md) → [다음 개발 일정과 완료 조건](09_NEXT_DEVELOPMENT_SCHEDULE.md) → [테스트 계획](../docs/09_TEST_PLAN.md) → [AWS·Android E2E](../docs/11_E2E_TEST_PLAN.md).

| 문서 | 참고할 내용 |
|---|---|
| [00 확정 사항](00_DECISIONS.md) | 사용자 선택, 발표·실기기 시연 범위 |
| [01 UI](01_UI_REDESIGN.md) | 공통 UI 개편과 화면·접근성 검증 |
| [02 검사 입력](02_SCREENING_INPUTS.md) | TMT-B·학습/회상의 최초 구현 조건과 팀 협의 항목 |
| [03 분석·FastAPI](03_SCREENING_BACKEND.md) | 실제 분석기 연결 시 계약·검증 항목 |
| [04 가이드라인](04_LLM_GUIDELINES.md) | 합성 설명·처리 경계·실패 검증 |
| [05 콘텐츠](05_CONTENT_300.md) | 300개 콘텐츠 선별·앱 연결·검수 조건 |
| [06 추천·난이도](06_RECOMMENDATION_AND_ADAPTATION.md) | 결과별 활동 구성·수준 검증 |
| [07 저장 범위](07_DATA_AND_PERSISTENCE.md) | 파일·번들 공급과 콘텐츠 DB 후보 |
| [08 통합·시연](08_INTEGRATION_AND_RELEASE.md) | 검증 명령·시연과 배포 조건 |
| [10 스크리닝 마무리](10_SCREENING_COMPLETION.md) | 세 모델 동시 연결·영역 판정 반영·검사 규칙 합의 (11-21) |
| [11 영역 판정·추천](11_DOMAIN_RULES.md) | 보편 기준(NHATS·ADNI) 영역 판정, 맞춤 활동 순서, LLM 입력 (11-21) |
| [12 서버 HTTPS](12_HTTPS_SERVER.md) | USB 없이 실제 모델: DuckDNS + Caddy, 담당·명령·보안 점검 (11-21) |

01~08은 작업 단위별 원래 범위와 설계 근거를 담는다. 실행 순서는 09의 최신 계획을 따르고, 구현 여부는 실제 코드와 [로드맵](../docs/04_ROADMAP.md)을 확인한다. 작업 번호와 함께 구현 범위, 자동 검증 명령·결과, 기기·빌드·실패 재현 조건을 남긴다. 키와 원본 검사 입력은 기록에 넣지 않는다.
