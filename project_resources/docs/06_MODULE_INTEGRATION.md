# 06. 스크리닝·퀴즈 프로그램·LLM 가이드라인 연결 설계

## 데이터 위치 통일 — 2026-10-30

앱용 데이터·선별 설정·기존 과제 참조·가공 도구·개발 원본은 모두 [cognitive_health_data/](../../cognitive_health_data/README.md) 아래에 있다. 원본과 라이선스를 보존하고 참조 경로만 변경했다. `bundled/`만 Flutter 자산으로 등록하며 `references/`·`raw/`·`tools/`는 APK에 넣지 않는다. `raw/`는 Git에서도 제외한다. LLM/HTTP/개인 DB 계약 변화는 없다.

## 새 콘텐츠 연결 결과 — 2026-10-30

실제 공급은 `cognitive_health_data/bundled/`와 `TrainingCatalog`를 우선한다. MultiPic 60개 그림/한국어 명명 자료, CC BY 한국어 이야기 3작품, 자체 문항/생성 규칙으로 300개 단위(고정 132·학습 72·생성 QA 96)를 연결했다. 기존 자체 한국어 문제와 비언어 과제 실행기를 재사용하고 9유형을 추가해 29유형을 지원한다. 검사 결과 기반 추천·유형별 오답률 자동 난이도·메모리 이력 경계는 동일하다. 모두 미평가일 때 균형 회차를 제공하며 미평가를 결핍으로 바꾸지 않는다.

`cognitive_health_data/tools/build_training_pack.py`가 출처·원본 규준·변형/검수 상태·정답/규칙·manifest·Dart 공급 데이터를 함께 만든다. 앱은 이미 포함된 데이터/이미지만 사용한다. 옛 `tools/build_question_bank.py`·`assets/datasets/`·영문 전체 은행·옛 DRM 자극은 실제 폐기했다. 아래 해당 파일이 존재한다는 서술과 원문 전체 반입/번역 계획은 과거 이력이다. [구성·유지/폐기·출처·제약](../../cognitive_health_data/README.md), [실행된 폐기 목록](../../cognitive_health_data/curation/legacy_retirement.json).

이야기는 본문을 가린 기억 질문, 이름 말하기는 자동 채점 없는 자기 확인, 연관 단어는 학습/새 단어 재인으로 제공한다. 원자료 규준/원래 DRM 임상 과제와 동등하다고 표현하지 않는다. 선별검사 그림·단어를 활동에 재사용하는 결정은 하지 않았으며 팀 검사 풀 확보 후 개념 중복 확인이 필요하다. API/모델/LLM 연결이나 개인 기록 DB를 추가하지 않았다. 실제 OpenAI 호출 보류는 유지한다.

## 최신 연결 범위 — 2026-10-30

[일괄 확정표](../development_plan/00_DECISIONS.md): 선별 300개는 앱 번들·파일/도구로 관리한다. 기존 20유형을 재사용하면서 새 자료에 필요한 renderer도 추가한다. 일반 프로그램은 검사 완료 후 시작하고 최근 결과/개인 수준을 같은 프로세스에서 유지한다. 로그인을 추가하지 않는다. 발표/실기기 시연이 현재 목표이며 실제 OpenAI 호출은 보류한다. 현재 홈의 검사 없는 프로그램 진입·화면 범위 결과 수명은 보완할 구현 항목이다.

DB는 콘텐츠만 저장하기로 확정했다. 개인 검사/활동/가이드라인·수준과 익명 수행 통계의 영구 저장 및 개인 이력 조회/동기화는 범위에서 제외한다. 앱 실행 중 결과 기반 추천과 회차 간 자동 난이도는 메모리로 유지하며 프로세스 종료 후 복원하지 않는다. 기존 서버 job·동의·임시 입력 정리와 운영 API 보호는 유지한다. [콘텐츠 DB 계획](../development_plan/07_DATA_AND_PERSISTENCE.md)을 따르며 아래 과거의 활동 기록/개인 저장 제안은 구현 범위가 아니다.

남은 작업은 [종합 개발 계획](../development_plan/README.md)을 따른다. HTTP Mock 서버의 실제 모델 연결과 LLM의 실제 생성 확인은 별도 작업이며, 현재 둘 다 완료로 표시하지 않는다. 새 콘텐츠는 기존 적합 자료를 유지하고 새 데이터셋에서 우선 300개를 선별·한국어 가공·저장해 공통 실행기에 연결한다. 아래 과거의 원문 전체 연결·13활동 미구현 표현보다 최신 범위와 실제 코드를 우선한다.

`tools/build_question_bank.py`와 `assets/datasets/`의 원문 변환 결과는 존재하지만, 한국어 검수·이용 조건·pubspec 등록·앱 공급 완료의 증거는 아니다. 새 데이터는 개발 중 가공하며 앱 실행 중 외부 원문 다운로드·번역에 의존하지 않는다. [선별 작업](../development_plan/05_CONTENT_300.md), [실제 모델/입력 보관 계약](../development_plan/03_SCREENING_BACKEND.md), [추천/난이도 검증](../development_plan/06_RECOMMENDATION_AND_ADAPTATION.md)에 책임을 나누었다.

## 결과 기반 다영역·적응형 프로그램 — 2026-10-23

현재 제품 흐름은 결과·LLM 설명→회차 준비→활동 안내/본 활동→완료 요약이다. 최신 사용자 요청에 따라 별도 연습 문제와 수동 난이도 버튼을 제거하고 오답률로 자동 조절한다. 단어를 외우는 학습 단계는 기억 활동의 필수 입력이므로 유지한다. 아래 이전의 13활동 순서 조정/20유형 미연결 설명은 이 절로 대체한다. 선별 콘텐츠 확장과 임상적 난이도 검증은 여전히 미완료다.

### 구성과 매핑

`ProgramActivity`의 20유형 capability/영역/skills와 `taskPracticeDomains`를 사용한다. CDT는 공간·계획, 그림 설명은 언어·의미, SFT는 언어·의미·집행, TMT-B는 집행·주의·속도, 지연 회상은 일화기억으로 연결하는 개발용 매핑이다. 성공한 supporting task가 있고 evaluated인 영역에 한해서만 명시적 demo_practice_suggested 또는 카탈로그에 존재하는 승인 추천을 반영한다. 원시 점수로 새 임계값을 만들지 않는다. 미평가 영역은 보강 판정 없이 일반 연습으로 포함한다. 실제 분석 adapter는 추후 계약/매핑 버전을 합의해야 한다.

먼저 지원되는 각 영역을 포함하고 남은 예상 시간에 보강 영역의 다른 유형을 추가한다. 유형 노출 이력으로 회차 사이에 순환한다. 기본 목표 900초, 다양성 목표 최소 7유형, 상한 12유형이며 콘텐츠 지원 범위가 좁으면 가능한 범위로 구성한다. 긴 수행 기록이 있으면 강제 시간 제한 대신 다음 회차 block의 본 문제 수를 줄인다. 예상 시간은 개발용 추정이며 실제 소요시간을 보장하지 않는다.

### 난이도와 응답

최초 수준은 0(화면 수준 1)이며 안내 후 바로 본 활동을 시작한다. 사용자 난이도 선택은 없다. 기록은 유형별로 회차 간 이어진다. 같은 문제의 반복 기록·중복 콜백은 승급 자료로 부풀리지 않는다. 시간 과제는 무작위 준비 간격을 포함한 독립 시행을 사용한다. 과거 practice 기록이 주입되어도 자동 조절 근거에는 포함하지 않는다.

오답률은 정오 판정이 있는 answered의 오답 수/답변 수다. 모름·건너뜀·시간 초과·중단·미채점은 분모/분자에서 제외하고 별도 기록한다. 초기 정책은 현재 수준의 서로 다른 유효 답변 최소 5개로 관찰 창을 구성한다. 오답률 20% 이하인 창이 연속 2개이면 한 단계 올리고, 60% 이상인 창이면 한 단계 낮춘다. 그 사이이거나 답변 수가 부족하면 유지한다. 단발 오답으로 변경하지 않고, 기존 80% 오답 하향 조건보다 어려움에 일찍 대응하도록 60% 개발값을 사용한다. 주의·억제는 반응/무반응 조건 각각 2개 이상 필요하고 두 조건의 오답률을 별도로 확인한다. 두 조건 모두 낮은 오답률이어야 승급하고 어느 조건이든 높은 오답률이면 하향한다. 안내 사용·조기 누름이 있는 창은 승급하지 않는다. 이 수치는 임상/논문의 최적값이 아니라 `ProgramPolicy`의 개발 설정이며 버전은 multidomain_error_rate_v2다.

일반 문제는 응답 기한 없이 실제 표시 후 시간을 기록한다. 무반응이 정답인 주의·억제에만 12초 창을 사용하며 PCPT 표적 표시 2초와 응답 창을 구분한다. 학습 3.5초/항목, 간격 0.75초, 유지 1.5초는 쉬운 시작 설정이다. 반응속도만으로 승급/하향하지 않는다. 회차 15분 종료 타이머는 없다.

수준은 자극과 부담을 실제로 바꾼다: 행렬 2/3/4칸 크기·기억 셀, Corsi 정순 1→2개→역순 2개, 탑 최단 1/2/3이동, 회상/짝 수, 도형 형태·각도, 간섭 빈도, 기호 대응 선택지 수 등이다. 자동 수준 변경은 다음 새 문제에 적용한다. 학습 후의 기억 묶음은 해당 회상/재인 종료까지 유지하고 새 학습부터 변경한다.

### 추가 콘텐츠 계약과 제약

`ProgramContentRepository`는 `supported`와 `create(activity, level, seed, practice, phase, learnedWords)`로 고정/생성 콘텐츠를 공급한다. 활동은 id, domain, skills, maxLevel, 예상 시간, sourcePaths, provenance, locale, contentVersion을 갖는다. 시행은 id, level, practice, 자극/선택지/정답·회상 판정 규칙, 학습 자료, phase, 행렬/공간/기둥 metadata와 준비 시간 조건을 갖는다. renderer는 동일 controller와 `QuizPreviewScreen(training:true)`를 사용한다. 외부 콘텐츠 adapter는 자기 지원 유형/수준만 노출해야 한다.

기존 한국어 유추·생활 지식과 기억 어휘를 재사용하며 도형·공간·탑은 규칙으로 생성한다. 단순 반응은 의미 있는 상위 수준이 없어 1수준으로 제한한다. Go/No-Go·유추/지식·어휘/선택 반응은 현재 지원 상한 2수준이며 나머지는 최대 3수준이다. 고정 문항이 적으면 중복 제외로 자동 승급 자료가 부족할 수 있다. 수준 이름만 바꾸지 않는다.

현재 20유형은 도형 회전·행렬 회전·공간 순서 기억·탑 옮기기·색 간섭·Go/No-Go·하트/꽃 규칙·화살표 간섭·관계 유추·단어 판단·생활 지식·단어 회상·짝 기억·연관 단어 기억하기·단순 반응·선택 반응·기호 대응·연속 반응·표적 찾기·공간 단서다. 이 목록은 확보한 과제 소스와 자체 한국어 문항으로 만든 Flutter 실행 가능 범위를 뜻한다. 원문 59,388행의 전체 번역·가져오기를 완료했다는 뜻은 아니다. 새로 조사한 외부 자료 연결은 후속으로 두고 이번에는 기존 콘텐츠의 실행 흐름을 마무리했다.

이번 콘텐츠 확장에서는 `korean_content_bank.dart`에 앱이 직접 작성한 한국어 문항 12개(관계 유추 5개, 생활 지식 6개와 공통 기억·어휘 목록)를 추가하고 기존 공통 renderer로 연결했다. 외부 영어 원문을 번역해 배포하지 않으며, 원자료의 문항 수·규준·난이도를 앱 콘텐츠에 부여하지 않는다. 문항은 `id`, 유형, 선택지, 정답, 영역/skills를 보존해 이후 허가된 importer로 교체할 수 있다. 현재 활동에서 확인 가능한 콘텐츠는 기존 고정 문항과 이 자체 작성 bank의 합계이며, 이미지·이야기·고령자 규준 데이터는 아직 번들하지 않았다.

추가로 필요한 자료: 검수된 한국어 유추/지식·단어/비단어 문제은행, 범주별 어휘와 의미 관계, 장면 설명·사건 순서 이미지, 이야기·그림·짝 기억 콘텐츠, 다양한 연관 단어 목록. 현재 20유형에 없는 장면·이야기·교대 연결을 연결한 것으로 표시하지 않는다. DRM은 한국어 ‘연관 단어 기억하기’로 포함하며 원본 MIT 고지를 활동 출처에 유지한다.

### 기록과 실패

`ProgramHistoryRepository`는 시행 결과·유형별 수준·관찰 창·시간 추정을 분리한다. 현재 `MemoryProgramHistoryRepository`만 제공하므로 앱 프로세스 종료 뒤 복원하지 않는다. 원본 회상 입력은 개수/정오로 변환하고 보관하지 않는다. screening assets·원점수·LLM 내용은 변경하지 않는다. HTTP 실패를 Mock 성공으로 대체하지 않는다.

프로그램 단어 학습은 중간 활동 전 완료되어야 하며, 동일 묶음을 회상한다. 실제 학습 종료와 회상 화면 표시의 monotonic 간격을 기록한다. 선별검사 지연 회상/TMT-B 수집기는 이번에 추가하지 않았다. 앱 background/뒤로가기 후 진행 문제는 중단으로 남기고 새 시도로 재시작한다. 결과는 활동 숙련 기록이며 인지능력 향상 점수로 환산하지 않는다.

## 원본 감사 후 GUI 수정 구현 — 2026-10-23

20유형의 핵심 규칙을 수정했다. 아래 감사는 수정 전 상태의 기록이다. 현재 구현은 원본과 동등한 검사 배터리가 아니라 짧은 시연이며 전체 문항은행·임상 채점·검증된 적응형 난이도는 포함하지 않는다.

- Tower: 시작/목표 그림, 기둥 용량 3/2/1, 맨 위 공 한 개 이동, 불가능한 이동과 이동 수, 목표 일치 자동 완료. 자체 목표 두 개는 도달 가능성을 테스트했다.
- Spatial Cueing: 고정점 → 유효/무효/중립 단서 → 좌우 X 표적 자동 진행. Vigilance: 휴식 원 → 준비 십자 → 글자 X 탐지. PCPT: X 제외 반응, 짧은 글자 표시와 응답 창 구분.
- Mental Rotation: 2D 도형 회전/거울상. Matrix: 5×5 패턴 학습 → 가림 → 비교. Corsi: 9개 공간 위치 자동 제시, 정순/역순 응답.
- Hearts/Flowers: 위치에 따른 같은 쪽/반대쪽 반응. Stroop·Flanker: 일치/불일치. Go/No-Go: jsPsych 도형과 PEBL 글자/후반 규칙 역전 protocol 분리, 역전 전 새 규칙 확인.
- 자유 회상·쌍 연합: 순차 학습 후 입력. DRM: 확보한 MIT 소스의 영어 citizen 목록 15개와 실제 학습 단어/미제시 유인어/중립어 반응 구분. 라이선스 고지 표시. 한국어 검증이나 일반 추천용 콘텐츠로 간주하지 않는다.
- 단순/선택 반응, 부호 대치, 어휘 판단, 유추, 지식 문항도 각 반응 규칙으로 구성. 한국어 문항·비단어 등 자체 자극은 원문 문항은행 전체를 연결한 것이 아니다.
- 시행/유형 결과에 정오·누락·오반응·반응시간 또는 회상/이동 관찰을 표시한다. 인지 점수·진단으로 합산하지 않고 입력 원문은 저장하지 않는다.

실제 프레임 표시 후 주입 가능한 monotonic clock을 시작하고 단계별 타이머로 진행한다. 기기 표시/터치 지연까지 보정한 연구용 반응시간은 아니다. background·뒤로가기 시 중단하고 늦은 콜백/중복 완료를 차단한다.

기본 시연 설정은 PreviewProtocol에 분리했다: 고정점 500ms, 단서 300ms, 단어 학습 2000ms, 간격 250ms, 지연 1000ms, 응답 창 3000ms. PCPT 표시 250ms, 임의 휴식 1000~2200ms도 시연 설정이며 임상 기준이 아니다. Matrix 학습은 사용자가 완료한다. 원본 전체의 빈도·반복 수·수준 조정을 재현했다고 주장하지 않는다.

진입: 인지 건강 프로그램 준비 화면 → 전체 20유형 연속 테스트 또는 20유형 중 선택해서 테스트. 기존 7유형/13활동은 별도 유지하며 2×2 정답은 글꼴 기호 대신 실제 셀로 그린다. 완료 시 활동별 결과를 표시한다.

자동 검증: format/analyze 성공, Flutter 테스트 129개 통과·live HTTP 6개 건너뜀. 사용자 emulator, 원 런타임 동등성, 전체 데이터 연결, 활동별 적응형 난이도와 스크리닝 기반 추천 검증은 미완료다.

## 원본 과제 대비 전체 GUI 감사 — 2026-10-22

결론: 현재 20개 미리보기는 원본 자료의 이름/분류를 참고해 만든 **자체 GUI 시안**이다. 원본 문제를 읽어 생성하지 않으며 어느 유형도 원본의 자극 생성·시간·반복·채점까지 모두 재현한 완성 구현이 아니다. 원본 경로 참조가 모두 있다는 테스트는 원본 충실도 검증이 아니다. 앱의 기존 7유형/13개 연속 활동도 자체 한국어 demo이며 별도로 평가해야 한다.

확인 범위: PEBL 14종의 about/지시문·주요 parameter와 코드, jsPsych 5종의 README/주요 timeline, 두 고정 문항 데이터셋의 형식 설명, Flutter content/controller/renderer와 기존 활동을 정적으로 대조했다. PEBL/jsPsych 런타임을 설치·실행하거나 사용자 emulator에서 재현하지 않았다. 아래 원본 설명은 저장소에 확보한 버전에 대한 설명이지 모든 변형의 공통 임상 기준이 아니다.

### 먼저 바로잡을 세 과제

- **Tower of London:** 실제 공/기둥 장치로 수행하는 형태와 컴퓨터 형태가 있다. 확보한 PEBL은 마우스로 조작하는 디지털 구현이다. 시작 배치를 규칙에 맞게 한 개씩 이동해 제시된 목표 배치로 만드는 과제이며, 변형별 기둥 용량·최소 이동 수·시간/이동 제한을 선택한다. 현재 GUI는 모든 기둥 용량을 3으로 놓고 목표를 문자로만 설명한다. 목표 그림·상태 비교·이동 수·완료 판정이 없어 목표 없는 공 이동에 가깝다. Tower of Hanoi의 크기 규칙을 임의로 추가해서도 안 된다.
- **Posner 공간 단서:** 중앙 응시점과 좌/우 상자 → 시간 제어된 방향 화살표 또는 상자 강조 → 실제 표적 → 좌/우 반응이다. 단서가 맞는 valid/반대 invalid/양쪽 neutral 조건의 정확도와 반응시간을 구분한다. 현재 GUI는 고정 왼쪽 단서와 수동 전환 후 별 하나뿐이므로 위치 응답 틀만 확인할 수 있다. 사용자가 표적 출현을 직접 시작하는 방식으로 원본 주의 전환 측정을 할 수 없다.
- **Vigilance:** 확보한 PEBL은 점 크기 변화가 아니다. 휴식 원 → 준비 십자 → 글자 자극을 자동 표시하고 목표 글자 X에만 반응한다(목표 글자는 설정 가능). 현재의 작은/큰 점은 자체적으로 만든 다른 과제다. 원본 이름/출처를 그대로 유지하려면 글자 표적·휴식/준비/표적 시퀀스로 다시 설계해야 한다.

### 20개 유형 대조표

공통 누락: 미리보기 controller에는 실제 시간 제어·정답 규칙·점수·난이도 조정이 없다. 아래의 ‘개념 반영’도 원본 완전 구현을 뜻하지 않는다.

| 유형 | 확보한 원본이 요구하는 수행 | 현재 GUI와 판정 | 원본 기반으로 만들기 위한 보완 |
|---|---|---|---|
| Mental Rotation | 회전된 두 도형이 같은지 거울상인지 판단. 확보한 Rotation.pbl은 평면 polygon 자극을 사용 | 같은 블록 그림을 화면 평면에서 회전할 뿐 거울상 조건 없음. ‘입체’라는 명칭도 확보 코드와 다름 | 실제 자극 정의·동일/반사 조건·각도/반복·정답을 분리. 3D가 필요하면 별도 과제로 정의 |
| Matrix Rotation | 확보 지시문은 5×5 패턴 학습 후 새 패턴이 좌/우 90° 회전인지 same/different 판단 | 2×2 원도형과 객관식 보기를 동시에 제시. 원본 절차 변경 | 순차 학습/테스트, 패턴 크기·각도·동일/다름 조건. 객관식 변형을 유지하려면 별도 protocol |
| Corsi | 화면의 9개 위치를 자동 순차 강조하고 같은/역순으로 재현. 길이·반복/종료 규칙 존재 | 규칙적 3×3 번호 버튼, 수동 다음 위치, 고정 길이 3. 공간 기억 개념만 반영 | 위치 배열·자동 강조/간격·정/역순·응답 종료·길이 조정 |
| Tower of London | 시작→목표 배치를 법적 단일 이동으로 달성. 변형별 제약/이동·시간 기록 | 목표 그림·판정 없음, 용량 모두 3, 수동 완료. 핵심 수행 누락 | 목표/현재 배치를 동시에 제시, 변형 선택·이동 검증·목표 비교·관측 기록 |
| Color Stroop | 글자 뜻 대신 잉크 색에 반응, 일치/불일치 조건 | 자체 한국어 두 불일치 자극만 있음. 기본 지시는 반영 | 조건 균형·색 식별성/선택 매핑·반복·정답/시간 |
| Go/No-Go | PEBL은 위치가 달라지는 글자 표적/비표적과 후반 반응 규칙 역전. jsPsych는 설정 가능한 도형·빈도·시간·무반응 판정 | 원/사각형 두 샘플을 두 소스의 공통 화면으로 표시. PEBL 고유 절차 누락 | 두 원본을 별도 protocol로 구분. 자동 trial/무반응 timeout·누락/오반응 기록, 필요한 경우 규칙 역전 |
| Hearts and Flowers | 하트는 실제 자극과 같은 쪽, 꽃은 반대쪽 버튼. 좌/우 공간 배치와 반복 조건 | 중앙 텍스트에 ‘왼쪽/오른쪽’을 적음. 실제 좌/우 자극 배치 없음 | 고정 크기 좌/우 자극 영역·중앙 응시·블록/조건·시간/정답 |
| Arrow Flanker | 가운데 방향에 반응, 주변과 일치/불일치 조건 비교 | 두 불일치 문자열만 있음. 기본 선택 개념 반영 | 일치 조건 추가, 화살표를 기하 도형으로 배치하고 시간/반복 제어 |
| Analogy | stem/단어쌍 choice/정답 index를 가진 원본 관계 유추 데이터 | 자체 한국어 빈칸 유추 2개. 원본 로딩/변환 없음 | 원본 stem/choice 변환기·한국어 의미 검수·정답/출처. 자체 문항은 별도 출처 유지 |
| Lexical Decision | 영어 단어/비단어 목록을 이용해 단어 여부 판단 | 자체 한국어 두 문자열. 판단 인터페이스만 반영 | 검수한 한국어 단어/비단어 목록, 길이·친숙도 등 자극 조건과 정답 정의 |
| Trivia | 원본 #Q/정답텍스트/보기로 구성된 객관식 | 자체 생활 지식 두 문항. 원본 로딩 없음 | encoding/정답·중복 처리·번역/문화 적합성·문항 버전/출처 |
| Free Recall | 단어를 설정 시간 간격으로 하나씩 제시 후 회상 | 세 단어 동시 표시/수동 가리기, 채점 없음. 학습 절차 변경 | 순차 제시·학습/간격/지연 protocol·단어 목록·중복/침입 처리 |
| Paired Associates | 관련/무관련/이름-단어 등의 짝 학습과 회상/재인, probe 방향과 조건 구분 | 두 단어-장소 짝 동시 표시 후 객관식. 연합 기억 개념만 반영 | 제시 순서/시간·짝 조건·probe 방향·회상/재인 방식 명시 |
| DRM False Memory | 의미 연관 목록과 제시하지 않은 lure를 사용해 실제 회상/오회상을 관찰 | 무관한 세 단어의 보았음/못 보았음. DRM 핵심 조건을 의도적으로 사용하지 않음 | 일반 재인으로 이름/출처 분리하거나 연구용 별도 protocol로 검토. 일반 훈련으로 자동 활성화 금지 |
| Simple RT | 자동 대기 후 예측하기 어려운 자극에 가능한 빨리 반응, RT 기록 | 사용자가 표적 표시 버튼을 누름. 반응시간 측정 불가 | 자동 대기·조기 반응·실제 표시 기준 시간·누락/반응 기록 |
| Choice RT | 설정된 여러 자극에 해당하는 반응을 신속하게 선택 | 원/삼각형 두 샘플, 수동 표시·시간/정답 없음 | 자극/버튼 매핑·연습·자동 시퀀스·선택수/timeout protocol |
| Digit Symbol | 숫자/기호 대응표와 probe로 반복 반응. 확보 소스는 정/역방향 mode 지원 | 3개 대응표와 두 숫자 선택. 기본 대응 개념 반영 | 대응표/방향 mode·자극 묶음·입력 방식·반복/시간 기록 |
| PCPT | 확보 소스의 구현된 Conners형은 X에는 반응하지 않고 다른 글자에 반응 | A에만 반응. 원본과 다른 선택 규칙 | X 제외 반응 규칙·표적/비표적 빈도·자동 반복/간격·누락/오반응 기록 |
| Vigilance | 휴식→준비 십자→글자, X일 때만 반응 | 점 크기 변화로 완전히 다른 자극/규칙 | 원본 시퀀스·목표/방해 글자·지연/응답창 복원 또는 자체 다른 과제로 명칭 변경 |
| Spatial Cueing | 응시점→유효/무효/중립 단서→좌/우 표적→위치 반응 | 고정 왼쪽 단서, 별 위치 두 샘플, 수동 전환. 기본 틀만 반영 | 중앙 응시점·단서 종류/유효성·자동 간격·표적 위치 균형·정확도/RT |

### 근거 파일

원본 값은 구현 의도 확인용이며 앱의 임상 규준으로 채택하지 않는다.

- [TOL 코드](../../cognitive_health_data/references/sources/pebl/battery/tol/TOL.pbl): Start의 변형 선택, Trial의 목표 비교와 이동 기록.
- [Vigilance 코드](../../cognitive_health_data/references/sources/pebl/battery/vigilance/vigilance.pbl), [영문 지시](../../cognitive_health_data/references/sources/pebl/battery/vigilance/translations/vigilance.pbl-en.json).
- [Spatial Cueing 코드](../../cognitive_health_data/references/sources/jspsych-timelines/packages/spatial-cueing/src/index.ts): Direction/Validity, fixation/cue/stimulus timeline.
- [PCPT 코드](../../cognitive_health_data/references/sources/pebl/battery/pcpt/pcpt.pbl): 구현/미구현 type 구분, targetletters/foilletter.
- [Matrix 지시](../../cognitive_health_data/references/sources/pebl/battery/matrixrotation/translations/matrixrotation.pbl-en.json), [Mental Rotation 코드](../../cognitive_health_data/references/sources/pebl/battery/rotation/Rotation.pbl).
- [Corsi 지시](../../cognitive_health_data/references/sources/pebl/battery/corsi/translations/corsi.pbl-en.json), [Paired Associates 코드](../../cognitive_health_data/references/sources/pebl/battery/pairedassociates/PairedAssociateLearning.pbl), [Free Recall 코드](../../cognitive_health_data/references/sources/pebl/battery/freerecall/freerecall.pbl).
- [Go/No-Go PEBL 지시](../../cognitive_health_data/references/sources/pebl/battery/gonogo/translations/gonogo.pbl-en.json), [jsPsych 구현](../../cognitive_health_data/references/sources/jspsych-timelines/packages/go-nogo/src/index.ts).
- [Hearts and Flowers 설명](../../cognitive_health_data/references/sources/jspsych-timelines/packages/hearts-and-flowers/README.md), [Flanker 설명](../../cognitive_health_data/references/sources/jspsych-timelines/packages/arrow-flanker/README.md), [DRM 코드](../../cognitive_health_data/references/sources/jspsych-timelines/packages/false-memory/src/index.ts).
- [Choice RT 설정](../../cognitive_health_data/references/sources/pebl/battery/crt/params/ChoiceRT.pbl.schema.json), [Simple RT 설명](../../cognitive_health_data/references/sources/pebl/battery/srt/SimpleRT.pbl.about.txt), [Digit Symbol 설명](../../cognitive_health_data/references/sources/pebl/battery/digitsymbol/digitsymbol.pbl.about.txt), [Lexical 지시](../../cognitive_health_data/references/sources/pebl/battery/lexicaldecision/translations/lexicaldecision.pbl-en.json).
- Analogy 자료 설명 (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json)), Trivia 자료 설명 (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json)).
- 앱 대조 대상: [샘플 목록](../../lib/features/programs/preview/quiz_preview_content.dart), [renderer](../../lib/features/programs/preview/quiz_preview_screen.dart), [수동 controller](../../lib/features/programs/preview/quiz_preview_controller.dart), [기존 13개 활동](../../lib/features/programs/program_content.dart), [기존 회차 controller](../../lib/features/programs/program_journey.dart).
- TOL의 실물/컴퓨터 수행 형태 보조 근거: [Fimbel et al., 2009](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0007263). 특정 변형을 선택하지 않고 실물 검사와 디지털 결과를 동등하게 해석하지 않는다.

### 기존 7유형/13개 연속 활동도 별도 점검

| 활동(개수) | 확인 결과 |
|---|---|
| 2×2 회전(2) | 자체 객관식. 원본 Matrix의 순차 5×5 판단과 다름. 문자열 도형은 기기 폰트에 따라 잘리고 정답도 문자로 나타남. 앞서 중단된 그래픽 수정은 연결되지 않아 미해결 |
| 색 간섭(2) | 잉크 색 선택은 반영. 불일치 두 문항뿐이며 반복/조건 제어·적응형 훈련 없음 |
| 관계 유추(2) | 자체 한국어 예시. 원본 데이터 미연결 |
| 지식(2) | 자체 한국어 예시. 원본 데이터 미연결, 의미기억 능력의 임상 점수 아님 |
| 기억(1) | 여섯 단어 동시 제시·수동 가리기와 정확 문자열 일치 개수. 원본 순차 제시·설정 지연과 다름, screening 지연 회상과 별개 |
| 반응(2) | 자동 대기는 있으나 고정 demo 1.5초/10초 제한. 미리보기 수동 반응 화면과 별개이며 원본 설정 재현/기기 타이밍 검증 없음 |
| 화살표(2) | 두 불일치 문항만 있고 일치 조건·균형 시퀀스 없음 |

### 후속 수정 기준

1. 각 유형에 자극/조건/정답/시간/반복/완료 규칙을 먼저 정의한다. 시작·목표·단서·현재 반응 규칙을 그림과 연습으로 알려준다.
2. 원본 충실 이식과 고령 사용자용 변형을 분리한다. 변형은 별도 protocol/버전/출처를 부여하고 원본과 같다고 표시하지 않는다.
3. TOL·Vigilance·PCPT·Spatial Cueing·Hearts and Flowers·Mental/Matrix Rotation의 의미 차이를 먼저 해결한다. DRM은 일반 재인과 이름을 분리한다.
4. GUI 테스트 외에 원본 규칙의 양성/음성 조건, 시간·무반응, 목표 도달, 학습 순서, 조건 균형을 검증한다. 원본 경로 목록 일치만으로 완료 처리하지 않는다.
5. 원본 runtime과 Flutter 실행·사용자 수동 확인·한국어/터치 타당성은 별도 검증한다. 문제은행 연결이나 난이도 조정은 이 사양이 안정된 뒤 진행한다.

이번 감사는 문서/소스 정적 대조이며 프로그램 코드를 수정하거나 Flutter/Python 테스트·APK를 다시 실행하지 않았다. 발견된 불일치는 아직 해결하지 않았다.

## 데이터 연결 전 GUI 틀 — 2026-10-22

`lib/features/programs/preview/`에 QuizPreviewSpec/Repository(자체 샘플과 원본 경로 참조), QuizPreviewController(수동 ready/stimulus/response/feedback/interrupted), Gallery/Screen(렌더링)을 추가했다. 디버그 홈에서만 진입하고 기존 ProgramJourney의 회차·추천·응답과 연결하지 않는다. 원본 자극/코드를 읽거나 서버 호출·저장·점수 집계를 하지 않는다. 원본 21개 자료 참조(19개 수행 소스 + 고정 문항형 2종)는 중복 Go/No-Go GUI를 공유해 20개 틀로 표현하며 자동 테스트가 index 경로의 누락을 확인한다.

기억은 수동 학습/가리기, 공간 기억은 위치 하이라이트/순서 입력, 탑은 기둥 선택과 공 이동, 반응은 수동 대기/표적/응답으로 시각적 상태를 확인한다. 입체 도형·탑·감시·DRM은 원본 과제 재현이 아닌 단순화/중립 자극이다. 실제 시간/정답/난이도 계약은 사용자 GUI 확인 후 각 source adapter와 별도로 붙여야 한다. 미리보기의 두 샘플은 난이도 등급이 아니다.

사용자 요구상 추천과 적응형 난이도는 최종 프로그램의 핵심 범위다. GUI 점검은 이를 제외하는 결정이 아니라 데이터/입력 틀을 먼저 확인하는 작업이다. 후속에 검증된 검사 특징→영역/세부능력→회차 구성과 활동별 연습 수행→시작 수준/난이도 조정을 분리하고 미평가 영역을 부족한 영역으로 해석하지 않는다.

## 최신 사용자 흐름 구현

OpenAI 설명 경계도 채팅 요청으로 연결했다. GuidelineService/Responses provider가 Mock 상태만 설명하고 분석 결과/추천을 변경하지 않는다. 결과 화면에서 pending→성공/실패를 독립 갱신하며 같은 job의 설명만 재시도한다. 실제 키 기반 생성은 미확인이고 선별 모델은 미구현이다. 설정·최소 전송 데이터·출처/버전·제한은 [API 계약](03_API_CONTRACT.md)과 [서버 안내](../../backend/README.md)를 따른다.

결과와 GuidelineContent를 한 화면으로 합치고, 세부 영역별 프로그램 목록/상세 라우트 대신 ProgramJourneyScreen에서 한 회차를 시작한다. 제공 자체 한국어 demo의 7유형/13개 trial을 program_content.dart에 분리했다. 원본 영어 문항·PEBL/jsPsych 소스와 제공 폴더는 수정하거나 번들에 복사하지 않았다.

카탈로그가 제공하는 영역과 지원 콘텐츠의 교집합으로 구성하고 승인 추천의 ID/영역을 먼저 배치한다. 미평가 영역의 활동도 일반 연습으로 포함할 수 있으나 정상·저하 판정이나 screening 점수로 바꾸지 않는다. 현재 Mock 결과를 이용한 데모 순서 조정이며 임상적 적응 난이도/치료 추천은 아니다. HTTP 카탈로그 실패 시 로컬 성공으로 대체하지 않는다.

버전은 ko_demo_journey_v1, 출처는 cognitive_health_data/references/demo/quiz.js다. 10개 선택형 문항과 정답은 제공 한국어 demo를 참고했다. 기억 활동은 6단어 동시 제시→사용자가 가리기→자유 회상으로 바꾼 시간 제한 없는 자체 변형이다. 반응 활동은 고정 1.5초 대기/신호 후 10초 demo 제한으로 바꿨고 UI 갱신·기기 지연의 영향을 받는다. 기존 browser의 순차 단어 제시·무작위 반응 대기와 동등하지 않으며 screening 지연 회상과도 별개다.

회차 응답·monotonic 경과시간·기억한 고유 단어 수·반응 시간은 별도 controller 메모리에만 두고 원문 회상 문자열은 유지/로그/전송하지 않는다. UI에는 회차 완료와 활동별 피드백만 표시하며 영역별 성적 비교·인지 총점은 계산하지 않는다. 종료·background/dispose와 중복 응답·재시작을 검증한다. 아래 최초 점검/일정의 미구현 표현은 당시 기록이며 최신 상태는 Progress를 우선한다.

최초 점검: 2026-10-15. 4단계 구현 갱신: 2026-10-16. 루트 코드·fixture·테스트를 읽어 확장 경계를 확인했다. **검사 확장과 분석 교체의 기반은 구현돼 있지만 세 모듈을 바로 연결할 수 있는 완성 구조는 아니다.** 아래 후속 클래스·서버 흐름·계약 보완은 설계 제안이며 이번 작업에서 구현하지 않았다. 최초 점검 당시 앱 기능은 3단계였다. 현재 4단계 HTTP Mock을 추가했으며 분석 출처는 계속 Mock이다. 아래 최초 표의 HTTP/결과 필드/typed 목록 관련 제한은 다음 보완 사항을 함께 읽는다.

요구사항은 [01](01_REQUIREMENTS.md), 현재 Flutter 구조는 [02](02_ARCHITECTURE.md), 로컬/HTTP 계약은 [03](03_API_CONTRACT.md), 단계 범위는 [04](04_ROADMAP.md), 검증 상태는 [Progress](../../Progress.md)를 따른다. 이 문서는 세 모듈 사이의 연결 책임을 정리한다. 인지 활동 제공과 임상적 예방 효과 검증은 구분하며 효과를 입증한 서비스로 표시하지 않는다.

## 4단계 당시 구현 기록 — 이후 OpenAI·연속 활동은 위 절 우선

ApiScreeningModule/ApiClient·FastAPI/OpenAPI를 추가해 실제 업로드·ID 매핑·상태 조회·같은 키 재시도·취소/세션 삭제를 연결했다. 입력 파일은 업로드 settle 이후 정리한다. TaskResult/DomainResult의 모델·매핑 버전/제한과 추천을 보존하며 주입형 typed ProgramRepository의 API 목록/상세를 사용한다. 표시용 guideline을 검사하지만 독립 LLM adapter·비동기 설명 controller·실제 분석 모드·게임 실행은 후속이다. 서버는 검증 후 원본을 버리는 단일 프로세스 메모리 Mock이며 DB/배포용 보관은 없다. [실행/계약 snapshot](../../backend/README.md) · [일정](../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md).

## 1. 최초 확장성 점검 — 아래 구현 전 상태

| 영역 | 코드에서 확인한 준비 | 연결 전 필요한 보완 |
|---|---|---|
| 검사 계획 | [ScreeningPlan/Step/Execution](../../lib/features/screening/domain/screening_plan.dart): 순서·phase·선행 조건·가변 진행률, 5종 검사/6단계 표현 | 입력과 선택한 분석 모드별 capability 분리. 현재 capability는 전역 상수이고 analysisReady는 기존 Mock 지원 의미 |
| 입력 수집 | CDT PNG/stroke와 audio capture, 시도 ID·protocol·monotonic 시간, recorder/player/file port와 fake | 새 검사 collector와 phase별 화면 추가. 현재 [app.dart](../../lib/app/app.dart)는 CDT 이외를 AudioInputView로 처리하므로 enum/capability만 켜서는 TMT/회상 실행 불가 |
| 분석 경계 | [ScreeningModule](../../lib/features/screening/domain/screening_module.dart)의 submit/getStatus/cancel을 controller에 주입, 취소·늦은 응답 처리 | HTTP adapter·서버 ID/asset 매핑·설정별 구현체 선택. 현재 앱 기본 생성은 Mock이고 moduleFactory도 MockScenario를 인자로 받음 |
| 결과 모델 | [models.dart](../../lib/features/screening/domain/models.dart): 입력/분석 상태 분리, 검사 목록 순회, 누락 미평가와 null 점수 | SessionInput.analysisMode는 mock 고정, 결과 파서는 schema 1.0/mock만 수용. scoring_system/model_version/metrics·영역 mapping_version/limitations·recommendations는 fixture에 있어도 현재 타입에 보존되지 않음 |
| 프로그램 | [ProgramRepository](../../lib/features/programs/program_repository.dart) 인터페이스와 Mock 구현 존재 | load()가 Map 목록만 반환. 화면에서 Mock을 직접 생성하고 전체 목록 표시. typed 모델·repository 주입·추천 연결·문항 공급·실행기 없음 |
| 가이드라인 | guidelineStatus와 nullable guideline, 실패 시 결과를 유지하는 화면/테스트 존재 | 별도 GuidelineService/Repository나 LLM adapter 없음. Map을 직접 cast하므로 schema 검증과 typed 모델 필요 |
| 퀴즈 데이터 | [제공 폴더](../../cognitive_health_data/references/README_ko.md): 고정 문항 59,388행·과제 원본 19종·한국어 브라우저 데모 13개 확인. 앱에는 목록 fixture 3개 | Flutter용 변환/카탈로그·renderer·정답 처리·활동 기록은 없음. 자료 제공·브라우저 데모·Flutter 실행을 구분 |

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

[cognitive_health_data/references/README_ko.md](../../cognitive_health_data/references/README_ko.md), [domain_index.json](../../cognitive_health_data/references/domain_index.json), [데모 설명](../../cognitive_health_data/references/demo/README_ko.md), [quiz.js](../../cognitive_health_data/references/demo/quiz.js), 읽기 도구와 보고서를 확인했다. 자료 확보일은 2026-10-02이며 이번 확인은 2026-10-15다.

| 자료 | 실제 확인 | Flutter 연결 방법 |
|---|---|---|
| Analogy Questions | sources/analogy_questions/dataset의 JSONL 20개, 9,672행. stem은 단어 쌍, choice는 단어 쌍 목록, answer는 0 기반 인덱스, prefix 포함 | 관계 유추 문항 adapter. 보기 수는 3~153개로 고정 4지선다가 아님. 초기 화면이 지원하는 소량만 검수해 공급 |
| OpenTriviaQA | sources/OpenTriviaQA/categories의 원문 22개, 49,716행. #Q 문제, ^ 정답 텍스트, A/B/C… 보기. 여러 줄 문제와 encoding fallback 존재 | 원문 reader→일반 지식 객관식 adapter. 정답 텍스트가 유일하게 일치하는 보기 ID로 변환 |
| PEBL | 선택된 수행 과제 .pbl 원본 14종과 파라미터·자극·공통 자료 | Flutter task controller/renderer로 별도 구현. .pbl을 QuizItem처럼 읽거나 그대로 Dart에서 실행하지 않음 |
| jsPsych timelines | TypeScript 원본 5종, README/의존성·자극 | task별 규칙/phase를 확인해 Flutter로 구현. 기존 npm/브라우저 런타임이 앱에 연결된 상태가 아님 |
| 한국어 demo | demo/index.html + quiz.js. 7개 영역/7개 task 유형, 총 13개 trial 구성 | 자체 작성 문항/자극/규칙을 내부 콘텐츠로 옮기고 Flutter 실행기 구현. 원문 데이터 번역이나 원본 프로그램 전체 port와 구분 |
| DRM 읽기 자극 | stimuli/episodic_memory/drm_word_lists.json의 단어 목록/유인 단어 | 학습 조건별 정답이 필요한 실험 자료. 단어 목록만 일반 기억 퀴즈/고정 정답표로 사용하지 않음 |

59,388은 **행 수**이며 고유 문항 수가 아니다. 19는 **중복 제거한 과제 원본 구현 수**이고 앱 실행 수가 아니다. 한국어 demo의 13개 trial은 원본 영문 문항/PEBL/jsPsych 소스를 복제·번역한 것이 아니라 과제 유형을 참고해 별도 작성된 내용이다. 현재 pubspec은 assets/mock만 읽으며 이 폴더를 Flutter에서 공급하거나 실행하지 않는다.

현재 폴더의 541개 원본 파일은 보존된 SHA-256 manifest (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json))와 모두 일치했다. 원격 재다운로드/실행 검증은 하지 않았다. 고정 source revision (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json))을 콘텐츠 버전 근거로 사용하고 원본을 덮어쓰지 않는다.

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

근거는 quiz_quality.json (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json)), summary.json (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json)), reader (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json)), audit 코드 (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json))다. 보고서를 쓰는 audit.py는 실행하지 않고 기존 보고서와 동일한 구조 검사만 read-only로 수행했다. 제외된 trivia.db는 exclusions (retired; [record](../../cognitive_health_data/curation/legacy_retirement.json))에 따라 카탈로그 입력으로 쓰지 않는다.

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

## 연관 단어 기억하기 한국어 적용 — 2026-10-23

사용자 요청에 따라 DRM을 20유형 활동 흐름에 유지하고 화면 이름을 '연관 단어 기억하기'로 변경했다. 제외/연구용 경고 대신 수행 안내를 표시한다. MIT citizen 목록 15개를 원본 순서대로 한국어로 번역하고 학습 항목(남자·나라), 미제시 연관어(시민), 무관어(연필)도 함께 변환했다. 원본 라이선스는 유지한다. 이는 한국어 데모 번역이며 단어 연상 강도·친숙도·번역 동등성 검증은 미수행이다. 아래 이전의 영어 전용/일반 활동 제외 설명은 이 결정으로 대체한다. 기존 13활동 실행기에 20유형을 추천 기반으로 통합하는 작업은 별도 남아 있다.
