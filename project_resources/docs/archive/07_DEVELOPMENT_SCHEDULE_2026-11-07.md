# 07. 개발 일정 안내

보관 문서. 2026-11-07 당시의 일정 안내이며 현재 순서는 [다음 개발 일정](../../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md)을 참고한다.

갱신일: 2026-11-07. 날짜·작업량·착수 조건의 기준 문서는 [09 다음 개발 일정](../../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md)이다. 전체 작업 범위는 [development_plan/README.md](../../development_plan/README.md)를 따른다. 이 파일은 docs에서 해당 계획으로 들어가는 안내이며 상세 일정·체크리스트를 중복 관리하지 않는다.

사용자 선택과 미정은 [00 확정표](../../development_plan/00_DECISIONS.md)에 한 번에 기록했다. 현재 목표는 발표/실기기 시연이며 외부 배포와 실제 LLM 호출은 후속/보류다.

## 달라진 계획

- 이전 단계별 프롬프트 대신 현재 구현 상태에 맞는 8개 작업 파일을 사용한다. 기존 로드맵 1~7단계 번호와 과거 기록은 유지한다.
- UI 통일·검사 선행 조건·콘텐츠 300개·29유형 연결은 구현되었다. 다음은 TMT-B·지연 회상 입력이며 사용자 기기 확인과 콘텐츠 검수도 남아 있다. 실제 OpenAI 외부 요청은 실행하지 않는다.
- HTTP Mock 연결, 실제 모델 추론, LLM 설명 생성은 별도 완료 조건으로 관리한다.
- 프로그램은 현재 7영역·29유형이며 카탈로그 300단위(고정 132·학습 72·생성 검증 96)를 번들에서 사용한다. 기존 웹 검토 도구로 검수하고 파일/도구로 관리한다. 관리자 웹·실행 중 문항 다운로드는 추가하지 않는다.
- DB는 콘텐츠만 관리하고 제품/구축 시점은 미정이다. 개인 이력·수준·익명 통계 영구 저장과 로그인은 제외한다. 같은 실행 중 최근 결과/수준은 이어 쓰고 완전 종료 후 다시 검사한다. 임시 입력·서버 요청 보호는 유지하며 외부 운영 HTTPS·정식 배포는 후속이다.

## 파일 안내

| 작업 | 계획 |
|---|---|
| 4주 일정·추정 작업량·미정 항목·모델 도착 시 변경 | [09 다음 개발 일정](../../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md) |
| 종합 현황·권장 순서·외부 의존·병렬 준비 | [전체 개발 계획](../../development_plan/README.md) |
| UI 디자인 | [01 UI 통일](../../development_plan/01_UI_REDESIGN.md) |
| 두 검사 실제 입력 | [02 TMT-B·지연 회상](../../development_plan/02_SCREENING_INPUTS.md) |
| 실제 모델·서버 | [03 스크리닝·FastAPI](../../development_plan/03_SCREENING_BACKEND.md) |
| 가이드라인 합성 검증·실호출 보류 | [04 가이드라인](../../development_plan/04_LLM_GUIDELINES.md) |
| 새 콘텐츠 | [05 선별 300개](../../development_plan/05_CONTENT_300.md) |
| 개인별 회차·난이도 | [06 추천·자동 난이도](../../development_plan/06_RECOMMENDATION_AND_ADAPTATION.md) |
| 콘텐츠 DB·문제 관리 | [07 콘텐츠 저장](../../development_plan/07_DATA_AND_PERSISTENCE.md) |
| 종합 검증·실기기 시연 | [08 통합·시연](../../development_plan/08_INTEGRATION_AND_RELEASE.md) |

11/09~12/04의 4주 일정은 개발자 1명·주 5일을 가정한 제안이다. 팀 모델 제공일·검사 규칙·회상 응답 방식·발표일은 미정이며, 필요한 결정이 늦으면 의존 작업의 완료일을 조정한다. 실제 모델은 실행 자료 확인 후 별도 추정으로 관리한다. 구현·자동 검증·기기 확인·배포는 각각 실제 수행한 범위만 완료 처리한다.

관련 기록: [로드맵](../04_ROADMAP.md), [Progress](../../../Progress.md), [검증 결과](../05_DECISIONS_AND_CHECKS.md), [UI 가이드](../08_UI_DESIGN_GUIDE.md), [서버 실행](../../../backend/README.md).
