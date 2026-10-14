# 6단계 — 자체 프로그램 1종 실행

제공된 cognitive_quizzes_7_domains/demo의 한국어 2×2 모양 회전 2문항을 Flutter 활동 한 종류로 연결하는 범위입니다. 원문 자료·browser demo·Flutter 실행을 구분하고 검사 결과와 활동 성적은 분리합니다.

```text
docs/04_ROADMAP.md의 6단계 첫 범위만 구현해줘. 루트 AGENTS.md, README.md, docs/01_REQUIREMENTS.md, docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/04_ROADMAP.md, docs/05_DECISIONS_AND_CHECKS.md, Progress.md와 실제 프로그램 fixture/Repository/목록/결과 모델·controller·테스트·SDK/의존성을 확인해줘. 현재 검사 입력과 분석 모드·기본 Navigator/상태 관리를 유지해줘.

실제 cognitive_quizzes_7_domains/README_ko.md, domain_index.json, demo/README_ko.md와 quiz.js, reports/sources.json·summary.json·quiz_quality.json, tools/read_quizzes.py를 읽어줘. 폴더와 실제 소스/문항은 원본으로 보존해줘. 고정 문항 59,388행·원본 과제 19종·별도 한국어 demo 13 trial을 Flutter 실행 수로 간주하지 마.

첫 대상은 demo/quiz.js의 source trial 1~2에 해당하는 한국어 2×2 모양 회전(matrix_rotation) 1종이야. grid/stimulus·choices·answer를 내부 cell/option 구조로 변환하고 정답을 검증해줘. proposal ID practice_matrix_rotation_ko_v1과 콘텐츠 버전을 정하고 카탈로그·추천·목록·상세를 함께 맞춰줘. 기존 demo_shape_match_01 카드의 이름만 바꿔 실행된다고 표시하지 마. 안내→실행→완료, stimulus renderer·활동 controller·응답/monotonic 반응시간·summary를 분리해줘. 실제 점수·임상 효과·개선 보장을 만들지 마.

docs/06_MODULE_INTEGRATION.md의 실제 포맷·프로그램 경계를 확인해줘. Map 목록/직접 Mock 생성을 typed 프로그램·콘텐츠와 주입 가능한 Repository로 보완하고 승인 recommendations의 program_id를 목록/상세에 전달해줘. 홈의 일반 목록도 유지해줘. executive→executive_function, 의미 기억 중심 long_term_memory→semantic_memory alias와 source_domain_code/content_mapping_version을 콘텐츠 분류용으로 보존해줘. program/item/source revision·schema/locale·검수/출처와 지원 renderer capability를 기록해줘. 아직 지원하지 않는 나머지 유형은 차단하고 13 trial 전체나 원문/PEBL/TypeScript 실행을 이번에 추가하지 마.

원문 adapter를 이후 추가할 때 Analogy는 0 기반 정답·단어 쌍/prefix와 3~153개 가변 보기, Trivia는 여러 줄·encoding fallback·유일한 정답 일치·26개 품질 flag·443개 중복을 처리해야 해. 이번에는 필요한 소량 한국어 demo만 연결하고 원문 전체를 앱 assets로 복사하지 마. 라이선스/고지·내용 검수 상태를 보존하고 source 표기를 제품 재배포 승인으로 간주하지 마.

원본 영어 문항 전체를 복사하지 말고 자체 소량 콘텐츠로 시작해줘. 기존 API/로컬 Repository를 재사용하고 미지원 stimulus는 명시적인 실행 불가 상태로 처리해줘. 반복 실행은 새 attempt로, 중복 탭·중단·뒤로가기·background/dispose는 완료와 구분해줘. 활동 성적을 screening score에 합산하거나 미평가 영역을 정상으로 바꾸지 마.

실행 순서·반응시간·완료 summary·반복·중단·미지원 stimulus와 기존 검사 회귀를 테스트하고 가능한 dart format lib test, flutter analyze, flutter test를 실행해줘. 서버 변경 시 관련 서버 테스트, Android/build 변경 시 debug APK도 확인해줘. 실패를 수정하고 실행 불가 원인을 기록해줘.

source 2문항의 변환/option 정답·고정 콘텐츠 버전·추천 ID·alias·미지원 renderer도 검증해줘. browser demo의 시간/회상 설정을 screening 지연 회상이나 임상 protocol로 가져오지 마. 단순 WebView 표시로 기존 controller/수집 계약과 실행 검증을 대체하지 마.

Progress·로드맵·설계/계약·검증·README를 갱신하고 변경 파일·콘텐츠/renderer 설계·검증·emulator 확인 순서·남은 콘텐츠/효과 검증 제약을 보고해줘. 사용자 수동 확인은 피드백 전까지 미확인으로 유지하고 이번에 여러 게임이나 확장 검사를 추가하지 마.
```
