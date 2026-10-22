# 06. 스크리닝·퀴즈 프로그램·LLM 가이드라인 연결 설계

## 최신 사용자 흐름 구현

OpenAI 설명 경계도 채팅 요청으로 연결했다. GuidelineService/Responses provider가 Mock 상태만 설명하고 분석 결과/추천을 변경하지 않는다. 결과 화면에서 pending→성공/실패를 독립 갱신하며 같은 job의 설명만 재시도한다. 실제 키 기반 생성은 미확인이고 선별 모델은 미구현이다. 설정·최소 전송 데이터·출처/버전·제한은 [API 계약](03_API_CONTRACT.md)과 [서버 안내](../backend/README.md)를 따른다.

결과와 GuidelineContent를 한 화면으로 합치고, 세부 영역별 프로그램 목록/상세 라우트 대신 ProgramJourneyScreen에서 한 회차를 시작한다. 제공 자체 한국어 demo의 7유형/13개 trial을 program_content.dart에 분리했다. 원본 영어 문항·PEBL/jsPsych 소스와 제공 폴더는 수정하거나 번들에 복사하지 않았다.

카탈로그가 제공하는 영역과 지원 콘텐츠의 교집합으로 구성하고 승인 추천의 ID/영역을 먼저 배치한다. 미평가 영역의 활동도 일반 연습으로 포함할 수 있으나 정상·저하 판정이나 screening 점수로 바꾸지 않는다. 현재 Mock 결과를 이용한 데모 순서 조정이며 임상적 적응 난이도/치료 추천은 아니다. HTTP 카탈로그 실패 시 로컬 성공으로 대체하지 않는다.

버전은 ko_demo_journey_v1, 출처는 cognitive_quizzes_7_domains/demo/quiz.js다. 10개 선택형 문항과 정답은 제공 한국어 demo를 참고했다. 기억 활동은 6단어 동시 제시→사용자가 가리기→자유 회상으로 바꾼 시간 제한 없는 자체 변형이다. 반응 활동은 고정 1.5초 대기/신호 후 10초 demo 제한으로 바꿨고 UI 갱신·기기 지연의 영향을 받는다. 기존 browser의 순차 단어 제시·무작위 반응 대기와 동등하지 않으며 screening 지연 회상과도 별개다.

회차 응답·monotonic 경과시간·기억한 고유 단어 수·반응 시간은 별도 controller 메모리에만 두고 원문 회상 문자열은 유지/로그/전송하지 않는다. UI에는 회차 완료와 활동별 피드백만 표시하며 영역별 성적 비교·인지 총점은 계산하지 않는다. 종료·background/dispose와 중복 응답·재시작을 검증한다. 아래 최초 점검/일정의 미구현 표현은 당시 기록이며 최신 상태는 Progress를 우선한다.

최초 점검: 2026-10-15. 4단계 구현 갱신: 2026-10-16. 루트 코드·fixture·테스트를 읽어 확장 경계를 확인했다. **검사 확장과 분석 교체의 기반은 구현돼 있지만 세 모듈을 바로 연결할 수 있는 완성 구조는 아니다.** 아래 후속 클래스·서버 흐름·계약 보완은 설계 제안이며 이번 작업에서 구현하지 않았다. 최초 점검 당시 앱 기능은 3단계였다. 현재 4단계 HTTP Mock을 추가했으며 분석 출처는 계속 Mock이다. 아래 최초 표의 HTTP/결과 필드/typed 목록 관련 제한은 다음 보완 사항을 함께 읽는다.

요구사항은 [01](01_REQUIREMENTS.md), 현재 Flutter 구조는 [02](02_ARCHITECTURE.md), 로컬/HTTP 계약은 [03](03_API_CONTRACT.md), 단계 범위는 [04](04_ROADMAP.md), 검증 상태는 [Progress](../Progress.md)를 따른다. 이 문서는 세 모듈 사이의 연결 책임을 정리한다. 인지 활동 제공과 임상적 예방 효과 검증은 구분하며 효과를 입증한 서비스로 표시하지 않는다.

## 4단계 당시 구현 기록 — 이후 OpenAI·연속 활동은 위 절 우선

ApiScreeningModule/ApiClient·FastAPI/OpenAPI를 추가해 실제 업로드·ID 매핑·상태 조회·같은 키 재시도·취소/세션 삭제를 연결했다. 입력 파일은 업로드 settle 이후 정리한다. TaskResult/DomainResult의 모델·매핑 버전/제한과 추천을 보존하며 주입형 typed ProgramRepository의 API 목록/상세를 사용한다. 표시용 guideline을 검사하지만 독립 LLM adapter·비동기 설명 controller·실제 분석 모드·게임 실행은 후속이다. 서버는 검증 후 원본을 버리는 단일 프로세스 메모리 Mock이며 DB/배포용 보관은 없다. [실행/계약 snapshot](../backend/README.md) · [일정](07_DEVELOPMENT_SCHEDULE.md).

## 1. 최초 확장성 점검 — 아래 구현 전 상태

| 영역 | 코드에서 확인한 준비 | 연결 전 필요한 보완 |
|---|---|---|
| 검사 계획 | [ScreeningPlan/Step/Execution](../lib/features/screening/domain/screening_plan.dart): 순서·phase·선행 조건·가변 진행률, 5종 검사/6단계 표현 | 입력과 선택한 분석 모드별 capability 분리. 현재 capability는 전역 상수이고 analysisReady는 기존 Mock 지원 의미 |
| 입력 수집 | CDT PNG/stroke와 audio capture, 시도 ID·protocol·monotonic 시간, recorder/player/file port와 fake | 새 검사 collector와 phase별 화면 추가. 현재 [app.dart](../lib/app/app.dart)는 CDT 이외를 AudioInputView로 처리하므로 enum/capability만 켜서는 TMT/회상 실행 불가 |
| 분석 경계 | [ScreeningModule](../lib/features/screening/domain/screening_module.dart)의 submit/getStatus/cancel을 controller에 주입, 취소·늦은 응답 처리 | HTTP adapter·서버 ID/asset 매핑·설정별 구현체 선택. 현재 앱 기본 생성은 Mock이고 moduleFactory도 MockScenario를 인자로 받음 |
| 결과 모델 | [models.dart](../lib/features/screening/domain/models.dart): 입력/분석 상태 분리, 검사 목록 순회, 누락 미평가와 null 점수 | SessionInput.analysisMode는 mock 고정, 결과 파서는 schema 1.0/mock만 수용. scoring_system/model_version/metrics·영역 mapping_version/limitations·recommendations는 fixture에 있어도 현재 타입에 보존되지 않음 |
| 프로그램 | [ProgramRepository](../lib/features/programs/program_repository.dart) 인터페이스와 Mock 구현 존재 | load()가 Map 목록만 반환. 화면에서 Mock을 직접 생성하고 전체 목록 표시. typed 모델·repository 주입·추천 연결·문항 공급·실행기 없음 |
| 가이드라인 | guidelineStatus와 nullable guideline, 실패 시 결과를 유지하는 화면/테스트 존재 | 별도 GuidelineService/Repository나 LLM adapter 없음. Map을 직접 cast하므로 schema 검증과 typed 모델 필요 |
| 퀴즈 데이터 | [제공 폴더](../cognitive_quizzes_7_domains/README_ko.md): 고정 문항 59,388행·과제 원본 19종·한국어 브라우저 데모 13개 확인. 앱에는 목록 fixture 3개 | Flutter용 변환/카탈로그·renderer·정답 처리·활동 기록은 없음. 자료 제공·브라우저 데모·Flutter 실행을 구분 |

따라서 상태 관리나 라우터를 전면 교체할 필요는 없다. 현재 경계를 유지하고 연결에 필요한 모델·주입 지점·adapter를 단계별로 보완한다. 현재 테스트는 가변 계획·입력·Mock 흐름을 검증하며 실제 서버·퀴즈 실행·LLM 연결의 증거가 아니다.

## 2. 연결 후 데이터 흐름 — 제안

```mermaid
flowchart TD
  subgraph App[Flutter]
    Input[계획과 검사별 입력 수집] --> Port[ScreeningModule HTTP adapter]
    Result[검사와 영역 결과 화면]
    Guide[가이드라인 화면]
    Catalog[프로그램 Repository와 목록]
    Play[stimulus renderer와 활동 controller]
    Summary[활동 완료 summary]
    Catalog --> Play --> Summary
  end
  subgraph Server[후속 FastAPI]
    Assets[동의와 자산 일치 검증] --> Job[분석 job]
    Job --> Adapters[검사별 모델 adapter]
    Adapters --> Normalize[결과 정규화와 승인된 영역 매핑]
    Normalize --> Recommend[버전 있는 추천 규칙]
    Normalize --> Approved[설명용 승인 결과]
    Recommend --> Approved
    Approved --> Guideline[GuidelineService]
    Guideline --> Checked[출력 검증 또는 정적 실패 안내]
    Items[검수된 문항 카탈로그]
  end
  Port --> Assets
  Normalize --> Result
  Recommend --> Catalog
  Items --> Catalog
  Checked --> Guide
  Guideline --> Provider[서버 전용 LLM provider adapter]
  Provider --> Guideline
```

그림은 목표 구성이다. 4단계 HTTP Mock은 구현했고 실제 모델·실행기·LLM은 후속이다. 입력은 분석 구현과 무관하게 수집한다. 서버는 검사 결과를 먼저 확정하고 그 결과에 맞는 추천과 설명을 만든다. LLM 출력이나 활동 성적이 확정 검사 결과로 되돌아가는 경로는 두지 않는다.

## 3. 유지할 경계와 추가할 책임

| 책임 | 현재/후속 구성 | 연결 규칙 |
|---|---|---|
| 검사 순회 | 기존 ScreeningController + Plan/Execution 유지 | 모든 검사 화면은 같은 세션과 step 상태를 사용. controller 복제 금지 |
| 앱 분석 | 기존 ScreeningModule 유지, 후속 ApiScreeningModule | submit(SessionInput)→analysis ID, getStatus(ID)→ScreeningResult, cancel(ID). UI는 모델별 서버 구현을 몰라도 됨 |
| 서버 모델 | 후속 taskType/protocol별 adapter registry | CDT·ASR/feature/classifier·TMT/회상 adapter를 분리. 지원 형식·protocol·버전을 등록하고 미지원 입력을 거절 |
| 결과 정규화 | 후속 ResultNormalizer + DomainMappingService | 제공된 출력 라벨/score 체계를 보존. 승인 mapping이 없으면 영역 해석은 미평가/제한 표시 |
| 프로그램 목록/문항 | 기존 ProgramRepository 보완 + 후속 문항 공급 경계 | 화면에 repository 주입. 로컬/HTTP 출처가 동일한 typed 계약 반환. 서버 recommendation의 program_id로 목록/상세 연결 |
| 프로그램 실행 | 후속 ProgramSessionController + renderer registry | stimulus type별 렌더러가 응답·monotonic 시간 수집. 검사 controller와 점수 저장 경로를 분리 |
| 설명 | 후속 서버 GuidelineService + LlmProviderAdapter | provider 요청/오류와 승인 결과·출력 검증 분리. Flutter는 검증된 Guideline을 표시 |

이 이름들은 제안이다. 인터페이스마다 빈 파일을 먼저 만들지 않고 4·5·6·7단계에 필요한 부분부터 구현한다. app.dart에 집중된 화면도 해당 기능을 구현할 때 관련 부분만 분리한다. 현재 moduleFactory를 일반 설정/의존성 주입으로 넓히고 프로그램 repository도 앱 구성에서 주입한다. MockScenario는 Mock 구현 내부 설정으로 남긴다.

기존 ScreeningModule은 세션 전체의 분석 job 경계이며 CDT/음성 화면을 생성하는 인터페이스가 아니다. 검사별 입력 화면/collector는 Flutter에, 검사별 추론 adapter는 서버에 둔다.

## 4. 스크리닝 모듈 연결

1. **4단계 HTTP Mock:** 기존 PNG+stroke JSON, 검증된 임시 WAV를 동의 후 업로드한다. session/plan/task/step/phase/attempt/protocol과 서버 session/attempt/asset ID 매핑을 검증한다. 임시 path는 앱 참조이며 서버 ID가 아니다.
2. **파일 수명:** 제출 전 collector, 제출 후 세션 소유를 유지한다. 업로드 중 취소는 요청 종료/늦은 응답 차단과 삭제를 함께 다룬다. 재시도에 필요한 파일을 먼저 삭제하지 않는다. 강제 종료 후 복원은 현재 지원하지 않는다.
3. **5단계 실제 adapter:** 팀의 가중치·전처리·라벨·protocol·검증 정보에 맞춰 서버 구현을 교체한다. 단순히 API URL이나 analysis_mode를 바꾼 것으로 실제 분석 지원을 표시하지 않는다.
4. **모드와 출처:** 연결 방식(local/HTTP)과 분석 출처(Mock/실제), 가이드라인 출처(Mock/LLM/template)는 별개다. HTTP fixture는 여전히 Mock 결과다. 실제 실패를 Mock 성공으로 대체하지 않는다. 혼합 출처를 허용할 경우 검사별 출처/버전과 집계 규칙을 계약에 추가하고 UI에서도 보존한다.
5. **7단계 새 입력:** TMT와 학습/회상 collector·화면, 화면 선택 분기와 모드별 capability를 함께 추가한다. 학습·회상은 같은 task 입력/결과 하나로 묶는다. 새 task ID를 넣기만 하거나 학습 없이 마지막 회상만 붙이지 않는다.

결과 파서·fixture·서버 serializer는 동일한 계약 버전을 사용한다. 실제 모드를 받아들이기 전 출처·score 체계·모델/매핑 버전·limitations·recommendations를 타입에 보존하고, 새로운 값을 화면에서 읽을 수 있게 한다. optional 필드 추가와 incompatible schema 변경은 구분한다. unknown enum은 조용히 정상 처리하지 않는다. 실제 응답을 mock으로 재표기해 기존 파서를 통과시키는 방식은 금지한다.

## 5. 제공 퀴즈 폴더 → 실제 활동 프로그램 연결

### 확인한 자료와 상태

[cognitive_quizzes_7_domains/README_ko.md](../cognitive_quizzes_7_domains/README_ko.md), [domain_index.json](../cognitive_quizzes_7_domains/domain_index.json), [데모 설명](../cognitive_quizzes_7_domains/demo/README_ko.md), [quiz.js](../cognitive_quizzes_7_domains/demo/quiz.js), 읽기 도구와 보고서를 확인했다. 자료 확보일은 2026-10-02이며 이번 확인은 2026-10-15다.

| 자료 | 실제 확인 | Flutter 연결 방법 |
|---|---|---|
| Analogy Questions | sources/analogy_questions/dataset의 JSONL 20개, 9,672행. stem은 단어 쌍, choice는 단어 쌍 목록, answer는 0 기반 인덱스, prefix 포함 | 관계 유추 문항 adapter. 보기 수는 3~153개로 고정 4지선다가 아님. 초기 화면이 지원하는 소량만 검수해 공급 |
| OpenTriviaQA | sources/OpenTriviaQA/categories의 원문 22개, 49,716행. #Q 문제, ^ 정답 텍스트, A/B/C… 보기. 여러 줄 문제와 encoding fallback 존재 | 원문 reader→일반 지식 객관식 adapter. 정답 텍스트가 유일하게 일치하는 보기 ID로 변환 |
| PEBL | 선택된 수행 과제 .pbl 원본 14종과 파라미터·자극·공통 자료 | Flutter task controller/renderer로 별도 구현. .pbl을 QuizItem처럼 읽거나 그대로 Dart에서 실행하지 않음 |
| jsPsych timelines | TypeScript 원본 5종, README/의존성·자극 | task별 규칙/phase를 확인해 Flutter로 구현. 기존 npm/브라우저 런타임이 앱에 연결된 상태가 아님 |
| 한국어 demo | demo/index.html + quiz.js. 7개 영역/7개 task 유형, 총 13개 trial 구성 | 자체 작성 문항/자극/규칙을 내부 콘텐츠로 옮기고 Flutter 실행기 구현. 원문 데이터 번역이나 원본 프로그램 전체 port와 구분 |
| DRM 읽기 자극 | stimuli/episodic_memory/drm_word_lists.json의 단어 목록/유인 단어 | 학습 조건별 정답이 필요한 실험 자료. 단어 목록만 일반 기억 퀴즈/고정 정답표로 사용하지 않음 |

59,388은 **행 수**이며 고유 문항 수가 아니다. 19는 **중복 제거한 과제 원본 구현 수**이고 앱 실행 수가 아니다. 한국어 demo의 13개 trial은 원본 영문 문항/PEBL/jsPsych 소스를 복제·번역한 것이 아니라 과제 유형을 참고해 별도 작성된 내용이다. 현재 pubspec은 assets/mock만 읽으며 이 폴더를 Flutter에서 공급하거나 실행하지 않는다.

현재 폴더의 541개 원본 파일은 보존된 [SHA-256 manifest](../cognitive_quizzes_7_domains/reports/upstream_file_manifest.json)와 모두 일치했다. 원격 재다운로드/실행 검증은 하지 않았다. [고정 source revision](../cognitive_quizzes_7_domains/reports/sources.json)을 콘텐츠 버전 근거로 사용하고 원본을 덮어쓰지 않는다.

### 7개 영역 코드와 실제 자원 매핑

폴더 index는 영역별 원본 참조 인덱스이며 앱 공통 Quiz schema가 아니다. 아래 alias는 **활동 콘텐츠 분류용 제안**이다. 검사 결과의 임상 영역 판정 규칙으로 사용하지 않는다. source_domain_code와 content_mapping_version을 별도로 보존한다.

| 폴더 domain_code | 앱 domain_id | 확보된 원본 과제/문항 | 한국어 demo와 필요한 실행기 |
|---|---|---|---|
| visuospatial | visuospatial | PEBL Mental Rotation·Matrix Rotation·Corsi Blocks | 2×2 모양 회전 2문항 → matrix_rotation |
| executive | executive_function | PEBL Tower of London·Color Stroop·Go/No-Go; jsPsych Go/No-Go·Hearts and Flowers·Arrow Flanker | 잉크 색 판단 2문항 → color_interference |
| language | language | Analogy Questions·PEBL Lexical Decision | 관계 유추 2문항 → analogy_multiple_choice |
| long_term_memory | semantic_memory | OpenTriviaQA | 기존 지식 2문항 → knowledge_multiple_choice |
| episodic_memory | episodic_memory | PEBL Free Recall·Paired Associate Learning; jsPsych DRM False Memory | 단어 학습·자유 회상 1회 → learned_word_recall |
| processing_speed | processing_speed | PEBL Simple RT·Choice RT·Digit Symbol | 단순 반응 2회 → simple_reaction |
| attention | attention | PEBL CPT·Vigilance; jsPsych Arrow Flanker·Spatial Cueing·Go/No-Go | 중앙 화살표 방향 2문항 → arrow_flanker |

executive와 executive_function은 문자열이 다르다. long_term_memory는 폴더 설명의 의미 기억/기존 지식 회상 중심 범위만 semantic_memory에 대응하며 장기 기억 전체와 동일하다는 뜻이 아니다. 과제는 여러 영역에 겹치므로 source+revision+path 기반 task ID로 한 번만 보존하고 domain_ids는 복수로 연결한다. 같은 Go/No-Go·Flanker를 영역마다 복제하거나 screening score로 재사용하지 않는다.

### 원본/데모 → 내부 콘텐츠 adapter

원본 보존 → source manifest 확인 → 유형별 reader → 품질 flag/한국어·내용 검수 → typed ProgramDefinition/StimulusItem 생성 → 소량 카탈로그 → Repository 공급 → renderer/활동 controller 순서다. domain_index의 resources[].path는 **패키지 루트 기준**으로 해석하고 sources 안의 승인 경로만 읽는다.

| 입력 | 내부 payload/정답 변환 | 보존할 추적 정보 |
|---|---|---|
| Analogy JSONL | stem/prefix를 관계 자극에 보존. choice의 쌍을 각각 안정된 option ID에 연결, answer 인덱스→correct option ID. choice 수와 pair 형식을 검증 | source revision·상대 파일·1 기반 행·원문 hash·변환/검수 버전. 보기 일부를 조용히 잘라내지 않음 |
| Trivia 원문 | tools/read_quizzes.py의 question/answer_text/choices를 읽음. 보기 label과 안정된 ID 유지, answer_text의 유일한 정확 일치로 정답 선택 | category 파일·source_line·encoding/품질 flag·원문 hash. 모호한 정답은 임의 수정 대신 격리/검수 |
| demo questions[] | domain 번호를 명시 alias로 변환. prompt/choices/answer 및 grid/stimulus/color, type=memory/rt를 task별 payload로 분리 | demo/quiz.js source hash·원 trial 번호·한국어 자체 콘텐츠 provenance·program/content/schema 버전 |
| demo memory/rt | questions만 추출하지 않고 memoryWords·학습 phase·지연/timeout·자극/응답 규칙을 activity protocol에 분리 | 목록·phase/protocol 버전·seed 또는 실제 대기/제시 시각·오류/중단 flags |
| PEBL/jsPsych | 소스·자극·규칙을 task별로 검토해 필요한 controller/renderer를 작성. task 파라미터와 stimulus를 별도 콘텐츠로 구성 | 원 source/revision/path·자극별 출처·새 구현/검수 버전. 원 런타임과 동등하다는 주장 금지 |

초기 변환기/샘플 카탈로그는 후속 구현이며 지금 생성하지 않았다. 서버에서는 표시 payload와 채점 정보/정답을 구분한다. 로컬 연습 demo는 합성 정답을 포함할 수 있으나 서버 채점이 필요한 배포 콘텐츠는 정답을 앱에 전송할지 별도 정책으로 결정한다.

내부 계약은 DatasetManifest, ProgramDefinition, StimulusItem, ProgramAttempt, ActivityResponse/Summary로 분리한다. program_id·item_id, dataset/source/version, source_domain_code/domain_ids, stimulus type/schema version, locale, 검수/라이선스 상태와 자극 참조를 보존한다. 활동 attempt는 screening attempt와 별도이며 선택 item/순서와 필요한 seed를 고정한다. 콘텐츠 갱신 중 진행 중인 활동의 문항/정답을 바꾸지 않는다.

### 실제 품질·출처 확인과 공개 범위

원본을 read-only로 다시 파싱한 결과:
- Analogy 9,672행의 정답 인덱스 범위 오류 0. 모든 stem/choice는 2개 단어 쌍이지만 보기 수는 가변이다. 보기 153개 등을 모바일 화면에 그대로 넣거나 임의 축약하지 않고 초기 지원 policy에서 제외/별도 검수한다.
- Trivia 49,716행 중 26행 검수 flag: 정답의 유일한 정확 일치 문제 7행, 중복 보기 24행이며 서로 겹친다. 같은 질문·정답 추가 행 443개. 원본/보고서는 보존하고 파생 카탈로그에서 제외/중복 정책을 기록한다.
- Trivia reader의 UTF-8→CP1252→Latin-1 추정 정책을 확인했고 현재 원문의 UTF-8 실패 37줄은 CP1252로 읽혔다. 이름·특수 문자 의미와 정답성은 별도 검수 대상이다. decoding 성공을 한국어 검수로 취급하지 않는다.

근거는 [quiz_quality.json](../cognitive_quizzes_7_domains/reports/quiz_quality.json), [summary.json](../cognitive_quizzes_7_domains/reports/summary.json), [reader](../cognitive_quizzes_7_domains/tools/read_quizzes.py), [audit 코드](../cognitive_quizzes_7_domains/tools/audit.py)다. 보고서를 쓰는 audit.py는 실행하지 않고 기존 보고서와 동일한 구조 검사만 read-only로 수행했다. 제외된 trivia.db는 [exclusions](../cognitive_quizzes_7_domains/reports/exclusions.json)에 따라 카탈로그 입력으로 쓰지 않는다.

원본 라이선스 표기는 Analogy README 본문 CC-BY-NC-4.0(메타데이터 other), OpenTriviaQA CC-BY-SA-4.0, PEBL 상위 GPL-2.0 및 개별 자극 조건, jsPsych MIT다. 이는 제공 파일의 표기 확인이며 제품 재배포 승인을 뜻하지 않는다. source별 고지/귀속·변환 기록과 별도 자극 조건을 유지하고 공개 범위는 실제 사용 조건 확인 후 결정한다. 한국어 demo도 자체 작성 범위·출처를 기록한다. 모든 파일에 프로젝트 루트 LICENSE를 일괄 적용하지 않는다.

### 6단계 첫 프로그램과 이후 실제 확장

첫 구현은 임시 '도형 위치 찾기' 가정 대신 **제공된 한국어 demo의 2×2 모양 회전 2문항(matrix_rotation)**을 대상으로 한다. 제안 program_id는 practice_matrix_rotation_ko_v1이다. 기존 demo_shape_match_01 목록 카드의 이름만 바꿔 연결된 것처럼 표시하지 않고 카탈로그 항목·renderer·추천 참조를 함께 맞춘다.

1. source trial 1~2를 내부 한국어 콘텐츠로 구성한다. grid 문자는 2×2 boolean cell 구조로 변환하고 선택지·정답을 검증한다. renderer는 grid/회전 선택을 표현한다.
2. 주입형 typed ProgramRepository와 프로그램 상세/콘텐츠 계약을 만들고 안내→실행→완료를 연결한다. task controller가 단일 응답·monotonic 반응시간·새 attempt·중단을 관리한다.
3. 해당 유형이 실제 실행될 때만 executable capability를 켠다. 원본이 있어도 renderer/콘텐츠 검수가 없는 나머지 프로그램은 준비 상태로 남긴다.
4. 이후 요청 범위에 따라 한국어 demo의 나머지 6개 유형을 하나씩 추가한다. 그다음 라이선스/한국어/정답 검수를 마친 원문 소량을 해당 adapter로 공급한다. 전체 13 trial/19종을 6단계 첫 요청에서 자동 구현하지 않는다.

실제 제공 demo의 회상은 6개 단어·제시 2,000ms·간격 250ms·회상 전 1,000ms를 쓰며 처리속도는 조기 반응 시 재시도·자극 후 10초 timeout과 자극 이후 reaction_ms를 구분한다. Flutter port에서는 이 값을 **활동용 demo protocol**로만 기록하고 실제 시각/표시·장치 정보를 수집한다. quiz elapsed_ms와 screening elapsed_ms를 합치지 않는다. 기억 활동은 새로운 항목 학습 후의 수행이지 7단계 screening 지연 회상 protocol이나 임상 검사 대체가 아니다. 총점/진단·7영역 점수 비교를 만들지 않는다.

브라우저 구현은 별도 체험용 참고다. index.html을 열어 확인할 수 있지만 Flutter WebView로 화면만 붙여 수집/동등성 검증이 끝났다고 하지 않는다. 이번 작업에서 브라우저·emulator 수동 실행, PEBL/jsPsych 런타임 실행은 하지 않았다.

### 검사 결과와 프로그램 추천 연결

검사 결과 → 승인된 영역 매핑 → 버전 있는 콘텐츠 추천 규칙 → 실행 가능한 program_id → ProgramRepository 상세/콘텐츠 → renderer 순서다. 7영역 콘텐츠가 있다는 이유로 기본 3개 screening에서 7영역 모두 평가됐다고 표시하지 않는다.

recommendations의 program_id/이유를 typed 결과에 보존하고 GuidelineScreen→ProgramListScreen에 전달한다. catalog에서 schema/콘텐츠 검수/renderer capability를 확인한 항목만 실행 추천한다. 미평가 영역에는 일반 활동 안내로 구분하고 홈 일반 목록은 추천 없이도 제공한다. LLM에는 승인된 프로그램 이름/ID/설명만 주며 원본 59,388행이나 정답표 전체를 보내거나 새로운 정답/문항/개인 점수를 생성하게 하지 않는다.

## 6. LLM API → 가이드라인 연결

### 생성 위치와 입력

LLM 호출·비밀키·provider SDK는 서버에만 둔다. 특정 provider/model은 아직 선택하지 않았으며 Flutter에 SDK/키를 넣지 않는다. provider 교체는 LlmProviderAdapter 안에서 처리한다. 모델 추론·영역 매핑·추천 규칙과 GuidelineService를 각각 분리한다.

GuidelineService는 **확정된 검사/영역 결과와 승인된 추천**으로 설명용 snapshot을 만든다. task/domain 상태, 검증된 score와 체계(있을 때만), 제한 사항, protocol·모델/매핑 버전, locale, 허용된 program_id/안내 문구를 필요한 범위로 포함한다. 처음에는 raw audio·그림·전사문·개인정보를 LLM에 보내지 않는다. 외부 텍스트가 필요해지면 별도 동의/전송 범위를 정하고 지시가 아닌 데이터로 처리한다.

LLM의 역할은 전체→영역→검사 순서로 승인 사실을 설명하는 것이다. 점수·진단·confidence·threshold·추천 대상 결정을 새로 생성하지 않는다. 사용자나 퀴즈 문항의 지시가 서버 정책을 바꾸지 못하게 한다. 외부 콘텐츠를 통한 간접 prompt injection 위험은 [OWASP 설명](https://genai.owasp.org/llmrisk/llm01-prompt-injection/)을 참고하며 아래 통제는 이 앱의 후속 설계다.

### 출력과 검증

기존 guideline 필드 overall_summary/domain_guidance/task_notes/limitations/next_steps를 typed 계약으로 만든다. LLM은 설명 필드만 반환하고 출처·provider/model/prompt/schema 버전·생성 시각·analysis/result 참조는 서버가 붙인다. domain/task/program 참조는 승인 목록 안에서만 허용한다.

출력 검증은 필수 필드·타입·길이·허용 ID, unknown 필드, 승인 결과와의 일치, 점수/진단 생성·과도한 효과 주장 여부를 확인한다. JSON Schema의 required와 추가 필드 제한은 [공식 object 문서](https://json-schema.org/understanding-json-schema/reference/object)를 근거로 적용할 수 있다. schema 통과는 내용의 정확성 보장이 아니므로 승인 사실 대조·한국어 검증 사례와 검수도 별도로 둔다. prompt만으로 금지 출력이 차단됐다고 기록하지 않는다.

현재 guideline은 Map 직접 cast라 잘못된 필드 타입으로 화면 예외가 날 수 있다. 서버 검사와 함께 Flutter typed parser도 실패를 명시적으로 처리하도록 바꾼다. 분석 결과·추천 모델은 LLM 응답을 역으로 덮어쓰지 못하게 한다.

### 비동기·오류 정책

검사 job 상태와 guideline 상태를 분리한다. LLM timeout·거부·출력 검증 실패·provider 오류가 나도 검사 결과는 유지한다. 초기 호환 정책은 guideline_status=failed, guideline=null, 앱의 기존 정적 실패 안내다. 이를 LLM 성공이나 Mock 분석 성공으로 표시하지 않는다.

후속 비동기 생성에서 pending→succeeded/failed 전환을 사용하면 GuidelineRepository/Controller로 해당 analysis/result ID의 설명만 재조회한다. **현재 ScreeningController는 분석 terminal 결과에서 polling을 끝내므로 pending 표시만 추가해서는 나중 설명이 자동 갱신되지 않는다.** 5단계에서 별도 조회/재시도 경계와 테스트를 함께 추가한다. 별도 endpoint는 API 합의가 필요하며 지금 존재하지 않는다.

LLM 재시도는 검사 추론을 다시 만들지 않는다. analysis/result revision + locale + prompt/schema/provider/model 버전으로 생성 식별/중복/캐시 정책을 정의한다. 결과가 새로 확정되면 이전 설명을 재사용하지 않는다. 새 세션·이탈·취소 후 늦은 응답도 현재 설명을 덮어쓰지 못하게 한다. 민감하지 않은 상태 코드·처리 시간·버전만 관측하고 입력/출력 원문은 로그에 남기지 않는다.

## 7. API와 구현 단계에 반영할 항목

| 단계 | 우선 작업 | 준비/완료 증거 |
|---|---|---|
| 4 | 기존 입력의 HTTP Mock 연결, ID/asset/동의, 주입형 분석·프로그램 repository, 출처 보존 | 앱/서버 serializer·OpenAPI·fixture 일치, 실패/취소/idempotency 테스트. 실제 모델 성공 의미 아님 |
| 5 | 검증된 모델 adapter, 정규화/영역/추천 분리, typed 결과·Guideline, 서버 LLM와 독립 설명 재시도 | 제공 자료·실행 범위 명시, provenance/버전 보존, invalid output/timeout에도 검사 결과 유지 |
| 6 | 제공 한국어 demo의 matrix_rotation 1종, typed 콘텐츠·주입형 Repository·활동 summary | 2문항 변환/정답·반응시간·중단·미지원 type·추천 전달 테스트 |
| 이후 콘텐츠 확장 | 실제 데이터셋의 라이선스·컬럼·한국어·task 유형 검수와 변환 | 원본→내부 schema 추적, 버전 고정·샘플 품질·renderer 호환성. 별도 승인 자료 없는 대량 수입 금지 |
| 7 | 기존 Plan/Execution 재사용, TMT/학습/회상 collector, 화면·분석 모드별 capability | 선행 학습·실제 지연·입력/결과 하나로 묶임, 3개/5개 계획 회귀 |

4단계에 구현한 /analyses 결과와 /programs 목록/상세를 우선 재사용한다. 콘텐츠 묶음/페이지, 활동 기록, 가이드라인 독립 조회가 필요해지면 새 계약을 합의한다. program-attempts는 screening attempts와 별도 리소스다. DB·인증·세션 보관은 현재 구현이 아니며 배포 범위에서 소유권/동의/삭제 정책과 함께 정한다.

후속 필드 추가는 schema·파서·fixture·UI·서버 테스트에 함께 반영한다. 현재 상위 schema_version 1.0을 단순히 버전 숫자만 바꿔 연결 가능하다고 간주하지 않는다. provider/vendor 세부 옵션이나 데이터셋의 미확인 컬럼을 공통 Flutter 계약에 그대로 노출하지 않는다.

## 8. 후속 검증과 팀에서 받을 자료

후속 테스트는 실제/Mock 모드 파싱과 provenance/버전 보존, 입력/asset 불일치, 모델별 실패와 누락 영역, 추천 ID와 콘텐츠 버전 일치, 미지원 renderer, 반복/중단/응답시간, LLM schema/승인 ID 위반·허위 점수/진단·prompt injection·timeout·늦은 설명을 포함한다. LLM 실패 후에도 프로그램 일반 목록과 검사 결과를 볼 수 있어야 한다.

팀에서 필요한 자료:

- 검사별 가중치/추론·전처리, 출력 라벨·score 체계·지원 protocol·버전·한국어/디지털 입력 검증 정보.
- 퀴즈 원본·읽기 도구·출처/라이선스 표기와 한국어 demo는 제공 폴더에서 확인했다. 남은 자료는 제품 사용 범위 확인·원문 한국어/내용/정답 검수·품질 flag 처리·선택한 유형의 추천 근거와 모바일 실행 검증이다.
- 승인할 검사→영역→프로그램 매핑과 버전, 가이드라인 문구/금지 표현·검증 예시.
- LLM provider·모델·지원 출력 형식·배포 지역·보관 조건·비용/timeout 정책. 비밀키는 문서나 앱 대신 서버 환경에만 설정한다.
- 서버/OpenAPI·접속 주소·동의/소유권·보관/삭제 정책. 4단계 backend는 로컬 Mock으로 구현했다. 모델/배포용 서버 계약·운영 주소/정책은 후속이다.

2026-10-15 콘텐츠 문서 작업에서는 원문 read-only 파싱·인덱스/자원 경로·541개 SHA-256 대조·저장된 품질 보고서와의 일치·데모 소스 구조 및 문서 링크를 확인했다. Flutter format/analyze/test·APK, 서버/LLM 호출·브라우저/PEBL/jsPsych/기기 실행은 수행하지 않았다. 콘텐츠 확보와 연결 설계는 Flutter 실행 완료가 아니다. 이전 자동 검증 기록을 새 연결 기능의 검증으로 사용하지 않는다.
