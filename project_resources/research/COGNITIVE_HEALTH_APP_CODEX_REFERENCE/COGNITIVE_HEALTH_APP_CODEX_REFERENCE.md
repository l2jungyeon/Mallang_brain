# Codex 개발 참고자료: 한국어 고령자용 Flutter 인지 건강 앱

- 문서 형식: UTF-8 Markdown. 일반 텍스트로 읽을 수 있으며, JSON 설계안도 이 파일 안에 포함했다.
- 자료 조사일: 2026-10-30, Asia/Seoul.
- 용도: 데이터 소스 선정, 콘텐츠 전처리, 과제 생성·판정, 난이도 조절, Flutter 구현을 위한 참고자료.
- 근거 상태: 아래의 **확인·제안·미확인·상업 허가 필요** 구분을 유지한다. 이번 파일 작성은 기존 조사 결과의 개발용 재구성이며 새 조사 결과를 추가한 것은 아니다.
- URL 표기: 본문의 모든 웹 링크에 실제 `https://...` 주소가 들어 있다. 마지막의 **실제 URL 전체 목록**에서는 주소 자체도 별도로 노출한다. ChatGPT 전용 인용 토큰이나 대화 참조 ID에 의존하지 않는다.

## Codex가 읽을 때의 핵심 맥락

1. 앱 흐름은 인지기능 선별검사 → 검사 결과·가이드라인 → 개인별 인지 건강 프로그램 → 활동 결과다.
2. 선별검사는 CDT, 그림 설명, 의미 유창성, TMT-B, 지연 회상으로 구성한다. 프로그램 자극 풀과 검사 자극 풀은 구별하여 관리한다.
3. 검사 결과는 보강 활동의 비중을 조절하는 참고 신호다. 특정 결과를 특정 능력의 결핍으로 단정하지 않고, 미평가 영역을 부족 점수로 처리하지 않는다.
4. 7개 영역은 시공간·집행·언어·의미 기억·일화 기억·처리 속도·주의다. 문항 수보다 활동 규칙의 다양성을 우선하며, 같은 규칙에서 단어·색만 바꾼 것은 새 유형으로 계산하지 않는다.
5. 회차는 약 15분을 예상하되 강제 종료하지 않는다. 일반 문제는 시간제한 없이 진행하고, 시간 구조가 핵심인 반응 과제는 자극 표시와 응답 가능 시간을 분리한다.
6. 쉬운 수준부터 시작한다. 아래의 입문 수치·선별 수량·자동 조절 방식은 개발 제안이며 임상적 기준이나 한국 고령자에게 검증된 난이도로 표시하지 않는다.
7. 원자료의 명명·친숙도·전형성과 앱의 추정 난이도·성공률을 분리한다. 특히 두 국내 전형성 연구의 척도 방향 차이를 보존한다.
8. 콘텐츠가 있다는 사실, 이용 허락, 한국 고령자 규준, 앱 수정판의 타당도, 인지 개선 효과를 별도로 판단한다. 파일에 없는 허가·규준·효과를 추정하여 채우지 않는다.
9. 한국어 자극과 허용 답안은 미리 가공·검수해 저장하는 구성을 우선한다. 유료 번역 API나 앱 실행 중 번역을 필수 의존성으로 두지 않는다.

## 문서 구성

- A~E: 기존 자료, 14개 후보 비교, 최종 조합, 대표 활동 20종, 가져오기 형식.
- 개발 데이터 부록: 원자료 측정값이 포함된 예시, JSON Schema, 시행·에피소드·생성기 기록 예시, 14개 출처 등록부.
- 실제 URL 전체 목록: 본문에서 사용한 공식 문서·논문·다운로드·라이선스의 전체 주소.

---

## 조사 본문: 자료 선정·활동 설계

조사일: **2026-10-30, 한국 시간**. 아래에서 **확인**은 공식 문서·논문·배포 파일을 확인했다는 뜻이고, **제안**은 개발 설계안이다. 콘텐츠 공개, 과제의 연구 사용, 한국 고령자 규준, 이 Flutter 앱의 타당도, 인지 개선 효과는 서로 다른 근거다. 이번 조합 자체의 인지 개선 효과나 임상적 유효성은 확인되지 않았다.

추천 출발점은 **MultiPic 한국어 자극 + 한국어기초사전 텍스트 + 기존 비언어 과제 + jsPsych + Simon Tatham의 일부 생성기**다. CNT 그림과 한국어 이야기 자료를 보완하고, 한국 노년층 규준 두 편은 이용 조건을 확인하여 연결한다. 영어 문제를 대량 번역하는 것보다 학습·회상·분류·계획·탐색 등 서로 다른 규칙을 확보하는 편이 목적에 맞다.

번역 판정: **① 안내 번역·구현으로 사용 가능 / ② 문항 번역 후 정답·표현 검수 필요 / ③ 한국어 자극·문항 재설계 필요 / ④ 현재 목적에 부적합**. 이 분류는 언어·문항 유효성에 관한 것이며, 라이선스 허가 여부와 별개다. 한국어 원자료의 ①은 번역 불필요를 포함한다.

## A. 기존 자료의 유지·보완 방향

| 기존 자료 | 유지할 부분 | 제외·보완할 부분 |
|---|---|---|
| Analogy Questions | 부분–전체, 도구–기능, 반대 관계처럼 한국어에서도 방향과 정답이 유지되는 관계를 소수 선별 | 굴절·파생형, 영어 철자·운율·문법, 번역 후 동의어가 합쳐지는 항목, 해외 인물 지식. 이름만으로 배포본을 확정할 수 없다. **relbert/analogy_questions라면 CC BY-NC 4.0으로 상업 허가 필요**.[ANA] |
| OpenTriviaQA | 생활·자연·도구 등 시점에 덜 민감한 사실 문항을 보조 활동으로 사용 | 연예·TV·스포츠·게임, 해외 문화 의존, 말장난, 정답이 변하는 사실. `for-kids`도 표현과 내용을 성인용으로 검수. 한국어 번역은 ②, 말장난 등은 ④.[OTQ] |
| PEBL | 회전, 계획, 전환, 억제, 탐색, 비언어 순서 등 과제 규칙과 구현 참고 | 영어 단어·문자 자극은 한국어·자체 기호로 재설계. 코드 포팅은 GPL 배포 조건 확인. 원래 검사명·규준을 수정한 앱에 그대로 적용하지 않음.[PEBL] |
| jsPsych | 버튼 응답, 자극 표시·응답 시간 분리, 타임라인과 시행 기록 | 완성된 인지 문항은행으로 취급하지 않음. 플러그인 코드와 예제에 포함된 외부 그림·단어의 권리는 별도 확인.[JSP] |

부족한 것은 단순한 ‘언어 문항 수’보다 **문장 이해·표현, 생활 의미 지식, 실제 학습 후의 연합·위치·순서·이야기 기억, 지속·분할 주의**다. 처리 속도도 정답 여부와 분리해서 기록할 구조가 필요하다.

**Corsi·숫자 폭·N-back을 일화 기억으로 채우지 않는다.** Corsi 원자료도 시공간 작업기억 과제로 설명한다. 일화 기억에는 새 학습 단계, 자극을 가린 유지 구간, 회상·재인 단계를 명시해야 한다. 단어 목록을 그림 목록으로 바꾸거나 같은 규칙에서 색만 바꾸는 것은 새 활동 유형으로 세지 않는다.[PEBL-CORSI]

검사 자극과 훈련 자극은 source item ID·개념 ID로 분리한다. 특히 선별검사의 지연 회상 목록·그림 설명 장면을 바로 훈련에 반복하지 않는다. 검사 결과는 영역별 보강 비중의 참고 신호로 쓰고, 미평가 영역의 값은 ‘미평가’로 유지한다.

## B. 후보 자료 비교표

### B1. 자료의 실체, 다운로드, 이용 조건

‘파일 확인’은 전체 자료의 모든 문항을 검수했다는 뜻이 아니다. 다운로드 링크는 조사일 기준이며, 업데이트되는 저장소는 실제 도입 때 버전·해시를 고정한다.

| ID·자료 | 공식 출처·직접 확보 경로 | 확인된 규모·형태와 확보 수준 | 수정·번역·앱 재배포·상업 이용 |
|---|---|---|---|
| MP **MultiPic** | [논문](https://pmc.ncbi.nlm.nih.gov/articles/PMC9304413/), [저자 소속기관의 v9 기록](https://portalinvestigacion.nebrija.com/documentos/668fc48cb9e7c03b01be0c65), [그림 ZIP](https://ndownloader.figshare.com/files/34462376), [CSV](https://ndownloader.figshare.com/files/61770304), [XLSX](https://ndownloader.figshare.com/files/61770301), [공식 API 메타데이터](https://api.figshare.com/v2/articles/19328939) | **그림 PNG 500개·한국어 규준 500행 실제 확인**. 한국어 행의 Number of Responses=78. v9, 2026-02-10. 명명·친숙도 등의 CSV/XLSX. API 설명의 언어 수와 파일의 언어 수가 달라 이 보고서는 한국어 500행만 확보 규모로 사용 | 배포 항목 메타데이터 **CC BY 4.0**. 그림·규준 항목의 출처·저자·라이선스·변경 내역 유지. 상업·수정·재배포 허용. 논문 라이선스만 보고 판단한 것이 아니라 저장소 메타데이터도 확인. 익명 다운로드 성공 |
| CNT **한국어 범주 이름대기 검사** | [PLOS 논문](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0247118), [Fig.1 그림 PNG](https://journals.plos.org/plosone/article/figure/image?download=&id=10.1371/journal.pone.0247118.g001&size=large), [점수 데이터 ZIP](https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0247118.s003&type=supplementary), [부록 DOCX](https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0247118.s004&type=supplementary) | **60개 그림이 한 판에 수록된 Fig.1 확인**. 생물 30·인공물 30. 한국어 건강 성인 221명, 45세 이상·고령층 포함. 공개 ZIP은 건강군·환자군 점수 XLSX 2개이며 그림 60개 낱장 ZIP이 아님. 부록은 규준표. 낱장 고해상도 자극 패키지는 미확인 | 논문·공개 그림은 **CC BY 4.0** 조건에 따라 사용. 잘라 쓰는 경우 변경 표시·가독성 검수. 별도 권리 표시가 추가된 원본을 받으면 해당 조건 확인. 상업 허용. 이식한 앱을 CNT 원검사와 동일하다고 표시하지 않음 |
| KN14 **노년층 명사 산출빈도·전형성·친숙도, Sung 외 2014** | [공식 소속기관 서지](https://pure.ewha.ac.kr/en/publications/production-frequency-semantic-typicality-and-familiarity-of-noun-/), [PDF](https://www.e-csd.org/upload/csd-19-2-213.pdf) | PDF 13쪽 실제 확보. **17범주 산출빈도**, 친숙도·전형성 평정은 **6범주**. 산출 45명·평정 78명, 60세 이상. 부록 표가 공개된 자료이며 별도 전체 CSV·개인 원자료 파일은 미확인 | **CC BY-NC 3.0**, 출처 표시. 비상업 수정·재배포 가능, **상업 허가 필요**. 앱에 규준표·목록을 추출하여 배포하는 계획도 허가 확인 대상으로 둠 |
| KN15 **55~74세 명사 범주 규준, Kim 외 2015** | [공식 논문](https://www.e-csd.org/journal/view.php?doi=10.12963/csd.15267), [PDF](https://www.e-csd.org/upload/csd-20-4-559.pdf) | PDF 11쪽 실제 확보. **10범주**, 산출 220명·평정 216명, 중복 참여를 제외한 전체 401명. 부록1 산출 본보기·빈도, 부록2 상위 30위까지의 전형성 z점수. 동률이 있어 정확히 300개라고 단정하지 않음. **친숙도 자체를 측정한 자료로 취급하지 않음** | **CC BY-NC 3.0**, **상업 허가 필요**. 전형성·빈도를 앱 문항 난이도 또는 사용자 능력 규준으로 직접 바꾸지 않음 |
| KRD **국립국어원 한국어기초사전** | [공식 사이트](https://krdict.korean.go.kr/kor/mainAction), [전체 다운로드 안내](https://krdict.korean.go.kr/download/downloadPopup), [2026-10 JSON ZIP](https://krdict.korean.go.kr/dicBatchDownload?seq=220), [XML ZIP](https://krdict.korean.go.kr/dicBatchDownload?seq=219), [저작권 정책](https://krdict.korean.go.kr/kor/kboardPolicy/copyRightTermsInfo), [API 문서](https://krdict.korean.go.kr/kor/openApi/openApiInfo) | 공식 설명 **약 5만 항목**. 뜻풀이·용례·품사·등급·의미 범주. 2026-10 전체 JSON ZIP 응답과 ZIP 헤더 확인; 전체 압축 해제·전 항목 검수는 미실시. 이 전체 다운로드 경로는 익명 접근 성공. API는 인증키 신청 필요 | 텍스트 기본 **CC BY-SA 2.0 KR**: 상업·수정·재배포 가능, 저작자 표시·변경물 동일조건 배포. **그림·영상·소리·발음 파일은 개별 라이선스**여서 텍스트 조건을 자동 적용하지 않음. 학습자 초급 등급은 고령자 난이도 규준이 아님 |
| SBC **Storybooks Canada 한국어** | [한국어 40편 목록](https://www.storybookscanada.ca/stories/ko/), [공식 원자료 경로 안내](https://www.storybookscanada.ca/about/source/), [원문 저장소](https://github.com/global-asp/sbc-source), [한국어 PDF 예시](https://www.storybookscanada.ca/pdf/ko/ko-0294_grandma.pdf), [작품별 권리 예시](https://www.storybookscanada.ca/stories/ko/0294/) | 목록의 한국어 이야기 **40편**. 텍스트·그림·오디오·PDF와 출처별 저장소. 예시 PDF 열림. 완성된 기억 과제·정답 은행이 아님. 원자료는 어린이 읽기 자료 | **작품별 CC 조건 확인**. 확인한 0294는 **CC BY 3.0**으로 수정·상업 재배포 가능. 글·그림·번역·낭독자를 기록. 사이트 또는 코드 라이선스로 모든 작품·오디오의 조건을 대체하지 않음. 익명 접근 가능 |
| PEBL **기존 배터리** | [공식 사이트](https://pebl.sourceforge.net/), [저자 저장소](https://github.com/stmueller/pebl), [소스 ZIP](https://github.com/stmueller/pebl/archive/refs/heads/main.zip), [GPL 원문](https://github.com/stmueller/pebl/blob/main/COPYING) | 공식 설명 **100개 이상 과제**, 문항 수가 아님. `battery/rotation`, `matrixrotation`, `corsi`, `tol`, `switcher`, `gonogo`, `pcpt`, `vsearch`, `digitsymbol` 파일 경로·개별 설명 확인 | 본체·다수 배터리 **GPL v2**. 상업 이용 자체 금지가 아님. 코드 복제·다른 언어로 포팅한 파생물 배포는 GPL·소스 제공 의무 확인. 코드와 개별 그림·폰트·원저작물 권리를 분리. 과제별 `.about.txt`·인용·추가 조건 확인 |
| JSP **jsPsych + touchscreen-buttons** | [공식 문서](https://www.jspsych.org/), [MIT 원문](https://www.jspsych.org/latest/about/license/), [소스 ZIP](https://github.com/jspsych/jsPsych/archive/refs/heads/main.zip), [터치 확장 논문·코드 경로](https://pmc.ncbi.nlm.nih.gov/articles/PMC11549123/) | 실험 엔진·플러그인·예제 코드. 고정 문항 규모 해당 없음. `visual-search-circle`, 버튼 응답, `same-different-image`, 타임라인 등을 재사용 가능. 터치 확장은 키 입력을 터치 버튼으로 에뮬레이션 | 본체와 확인한 터치 확장 **MIT**. 저작권·허가문 포함 시 수정·상업 배포 가능. 예제의 외부 그림·단어는 별도. 한국어 고령자용 콘텐츠·검증이 자동 제공되는 것은 아님 |
| STP **Simon Tatham Portable Puzzle Collection** | [공식 페이지](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/), [소스 tar.gz](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/puzzles.tar.gz), [MIT 원문](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/licence.html), [Net](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/net.html), [Fifteen](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/fifteen.html), [Pattern](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/pattern.html) | 여러 퍼즐의 **생성·판정 C 코드**. 고정 문항 수가 아님. 우선 Net, 확장 때 Fifteen·Pattern 선택. 소스 다운로드 경로 확인 | **MIT**, 저작권·허가문 유지 시 수정·상업 배포 가능. 임상 과제 또는 한국 고령자용 검증 자료로 표시하지 않음. 다른 사람이 만든 모바일 포트의 코드는 별도 라이선스 확인 |
| ANA **Analogy Questions 비교 배포본** | [relbert 카드](https://huggingface.co/datasets/relbert/analogy_questions), [파일 탭](https://huggingface.co/datasets/relbert/analogy_questions/tree/main), [저자 자료 안내](https://github.com/asahi417/AnalogyTools) | 여러 하위집합. 카드 예: Google validation 50/test 500, BATS 199/1,799. 영어 관계 문항. 사용자의 실제 배포본·버전은 명칭만으로 미확정 | 확인한 카드·저자 안내는 **CC BY-NC 4.0, 상업 허가 필요**. 하위 원자료의 출처·조건도 보존. 상업 버전에서는 독자적인 한국어 관계 문항을 별도 작성하는 대안 |
| OTQ **OpenTriviaQA** | [저자 저장소](https://github.com/uberspot/OpenTriviaQA), [ZIP](https://github.com/uberspot/OpenTriviaQA/archive/refs/heads/master.zip), [LICENSE](https://github.com/uberspot/OpenTriviaQA/blob/master/LICENSE) | ZIP 실제 확보. **22개 범주 파일·`#Q` 표식 49,716개** 직접 집계. 고유·유효·한국어 적합 문항 수와 다름. 일부 파일은 UTF-8로 바로 해독되지 않아 인코딩별 처리 필요 | **CC BY-SA 4.0**. 상업·번역·재배포 허용, 출처·변경 표시와 번역 문항의 동일조건 배포. 저장소가 부여한 라이선스와 문항 사실의 정확성은 별개 |
| KLP **Korean Lexicon Project** | [공식 논문](https://www.accesson.kr/cogpsych/v.29/4/395/17692), [PDF](https://www.accesson.kr/cogpsych/assets/pdf/17692/journal-29-4-395.pdf), 논문이 제시한 배포처 `http://klexicon.org` | 논문·PDF 열림. **단어 30,930개 + 비단어 30,930개**, 대학생 52명. 논문은 DB 다운로드를 안내하지만 조사 환경에서 배포처가 열리지 않아 **현재 데이터 확보는 미확인** | 데이터의 수정·재배포·상업 조건 **미확인**. 논문 공개를 데이터 허가로 대체하지 않음. 저자에게 파일·라이선스 확인 후 확장 |
| HR **Han River 그림 설명 자료** | [2024 공식 논문](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/full), [PDF](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/pdf), 본문 Fig.3A | 한국 문화·언어를 고려한 **장면 1종**, 고령자 포함 비교연구. 논문 그림·AOI 설명 공개. 원데이터는 윤리 조건으로 즉시 공개되지 않는다고 명시 | 논문은 **CC BY**, 그러나 원 장면은 `D2022-0004KR` 권리 표기. **앱용 원본의 수정·재배포·상업 조건 미확인**, 저자 확인 후 채택. 논문 CC BY가 다른 종류의 권리까지 허락한다고 판단하지 않음 |
| ARA **ARASAAC** | [공식 검색](https://arasaac.org/pictograms/search), [이용 조건](https://arasaac.org/terms-of-use), [공식 다운로드 설명](https://aulaabierta.arasaac.org/en/signage-of-public-spaces-and-services-with-arasaac-pictograms) | 개별 픽토그램 다운로드 기능 확인. 현행 전체 총량·한국어 고령자 명명 규준은 미확인. 생활 행동 아이콘 보완 가능 | **CC BY-NC-SA**, 출처·Sergio Palao·Gobierno de Aragón 등 저작자 표시, 동일조건. **상업 허가 필요**. 정확한 판번호는 채택 파일의 표시를 따름 |

### B2. 인지 매핑·한국어 타당성·입문·구현·우선순위

주·보조 매핑은 이 앱 설계를 위한 해석이다. 원자료의 임상 진단 분류를 의미하지 않는다. 구현 부담 ‘낮음’은 자산·JSON 중심, ‘중간’은 생성 규칙·시행 상태·터치 UI 추가, ‘높음’은 C 포팅·정밀 시간 기록·말하기 판정 등을 뜻하며 개발 기간 추정은 아니다.

| 자료 | 주된 영역 / 보조 영역·사용 부분 | 한국어·고령자·①~④ 판정 | 입문 → 다음 수준 **[개발 제안]** | Flutter 부담·우선순위 |
|---|---|---|---|---|
| MP | 명명: 언어 / 의미·시지각. 분류: 의미 / 언어. 새 학습 후 재인·짝·위치는 일화 / 주의·공간 | 한국어 명명·친숙도 있음. 고령자 전용 규준 확인 안 됨. **한국어 이름 자료①**, 목록·오답·학습 에피소드 **③** | 익숙하고 명확한 자극, 자유 명명에 의미 단서 → 단서 감소. 기억은 3개 → 4~5개. 단어·그림 교체만으로 새 유형을 세지 않음 | 낮음~중간. **1순위**: 한 풀을 여러 규칙에 사용 가능 |
| CNT | 언어 명명 / 의미·시지각. 생활 사물 그림 보완 | 한국어·고령층 포함 근거 있음. 자극①, 앱용 허용 답안·기억 문항③. 총점 규준은 개별 그림 난이도 규준이 아님 | 생활 물건 20개 선별, 가독성·명칭 확인 → 단서 축소·새 범주 추가. 고정 60개로 장기 변형에 한계 | 중간. **2순위**: 고령자 관련 근거와 상업 가능성이 장점, 낱장 품질이 변수 |
| KN14 | 의미 범주·친숙도 기반 선별 / 언어 인출, 기억 목록 구성 | 한국어 60세 이상. 어휘·규준①, 문항③. 17범주 모두에 친숙도 규준이 있는 것은 아님 | 원자료에서 익숙한 항목 중심 → 덜 전형적인 항목은 별도 파일럿. 전형성 낮음이 반드시 훈련상 더 나쁨을 뜻하지 않음 | 추출 중간. **1순위 연구 참고·출시 사용은 허가 후** |
| KN15 | 의미 범주 구조·전형성·산출빈도 / 언어 | 한국어 55~74세. 어휘·규준①, 문항③. 75세 이상 일반화 미검증 | 대표적인 범주 항목 → 경계 항목 제외 후 유사 범주 구별. 개·강아지 등 중복 개념을 무조건 서로 다른 기억 항목으로 쓰지 않음 | 추출 중간. **1순위 연구 참고·출시 사용은 허가 후** |
| KRD | 의미 지식·문장 이해 / 언어·주의. 명사뿐 아니라 동사·용례 선별 | 한국어①, 실제 문제·비단어·목록③. 고령자 규준 없음 | 생활 명사·단순 동사, 짧은 뜻풀이 → 유사 기능·역할 구별. 초급 표시는 후보 필터이며 난이도 정답이 아님 | 낮음~중간. **1순위**: 사전 텍스트를 미리 가공해 오프라인 사용 |
| SBC | 읽을 때 보이는 내용 이해: 언어 / 의미. 가린 뒤 새 사건·순서 회상: 일화 / 언어 | 한국어 번역 있음. 표현 검수②, 성인용 기억 과제③. 고령자 규준 없음 | 일상 장면 2문장·3사건 → 4문장·4사건, 단서 축소. 원래 Level 1~5를 고령자 난이도로 쓰지 않음 | 중간. **2순위**: 저작권이 확인된 일상 소재 6~8편만 선별·각색 |
| PEBL | 회전·재구성: 공간 / 주의. TOL: 집행 계획 / 공간. Switcher: 집행 전환 / 주의. Go/No-Go: 집행 억제 / 지속 주의. DSST: 속도 / 탐색·작업기억 | 도형·공간①, 단어·영문·색 이름은③ 또는④. 한국 고령자 Flutter 수정판 검증 없음 | 회전 90도, 계획 최단2이동, 명시 전환2규칙, 충분한 응답시간 → 복잡도·거리·전환 증가. 원본 파라미터 존재와 이 입문값 검증은 구별 | Dart 독립 구현 중간·코드 포팅 높음. **1순위 기존 자산 유지**, GPL 경로 결정 |
| JSP | 탐색·반응·동일/상이·기억 시행 제어. 영역은 구성한 규칙에 따름 | 안내①, 한국어 자극 구성③. 엔진 자체를 7영역 자료로 중복 집계하지 않음 | 탐색4자극 → 8자극, 큰 2버튼. 표시 시간과 응답 시간을 따로 설정 | 오프라인 WebView 중간, 네이티브 재구현 중간. **1순위 엔진·프로토타입** |
| STP | Net: 공간 관계·연결 / 집행 제약 추론. Fifteen: 계획 / 공간. Pattern: 규칙 추론 / 공간 | 숫자·선·위치 중심①, 한국 고령자 검증 없음 | Net 2×2·고정 타일 단서 → 3×3·단서 감소. Fifteen 3×3·최단2~4이동 → 거리 증가. Pattern 3×3 → 4×4는 이후 검토 | 중간~높음: C FFI 또는 사전 생성 후 Flutter 판정기. **Net 1순위**, 나머지 확장 |
| ANA | 관계 유추: 의미 / 언어·집행 추론 | 관계 유지분②, 한국어 관계 재작성③, 영어형태·말장난④. 고령자 근거 없음 | 구체적 관계·2선택지 → 유사 관계·3~4선택지. 선택지 축소 때 유일 정답 재검사 | 낮음. **허가 전 출시 보류**, 동일 관계의 자체 문항 대안 |
| OTQ | 오래된 일반 지식 인출: 의미 / 언어. 실행·일화 과제 수를 채우지 않음 | 일반 사실②, 문화지식·말장난④. 한국 고령자 근거 없음 | 생활 사실·2보기 → 근접 오답3보기. 고정 문항에 검증된 고령자 난이도층 없음 | 낮음. **3순위·보조 20문항 이내 목표** |
| KLP | 어휘 판단: 언어 / 속도·주의 | 한국어 자료이지만 대학생 자료. 비단어·노년층 친숙도③. 현재 파일·권리 확인이 선행 | 익숙한 실제 단어와 사전·방언·활용형을 검토한 비단어 → 길이·근접성 조절 | 확보되면 낮음, 검수 중간. **보류** |
| HR | 연결 발화·동사·문장 표현: 언어 / 시각 탐색·집행 조직 | 한국어·고령자 연구 근거 있음. 안내①, 앱 판정③ | 한 행동에 초점·질문 단서 → 여러 행동 관계 설명. 장면1개이므로 장기 문항은행 역할은 제한 | 그림 표시 낮음, 표현 자동채점 높음. **허가 확인 후 확장** |
| ARA | 행동·물건 개념, 문장 구성용 보조 아이콘 / 시지각·언어 | 한국어 명명·고령자 친숙도③. 추상 픽토그램을 실제 사물 그림과 같은 규준으로 취급하지 않음 | 구체적 생활 행동 → 비슷한 행동 구별 | 낮음~중간. **상업 허가 필요·예비 후보** |

### 번역·문항 검수 규칙

1. **정답 보존:** 관계 방향·질문의 범위·정답의 유일성을 한국어에서 다시 판정한다. 영어 원정답을 그대로 정답으로 지정하지 않는다.
2. **어휘 충돌:** `sofa/couch`처럼 한국어에서 동일 개념·표현으로 합쳐지는 쌍을 탐지한다. 동음이의어 ‘배·차·밤’은 표제어만으로 연결하지 않고 뜻 ID·개념 ID를 보존한다.
3. **언어 형식 의존:** 영어 비교급·복수·철자·동음·운율이 핵심이면 ④. 단어를 한국어로만 바꾼 DRM류 연상 목록은 유효성을 보장하지 못하므로 한국어 연상 구조부터 ③ 재설계한다.
4. **기억의 신·구 구분:** 학습 항목과 미학습 항목은 해당 에피소드 기준으로 분리한다. 새 그림 파일이어도 같은 사물·동의어이면 새 개념으로 세지 않는다. 목표와 오답의 친숙도·범주·단어 길이를 대략 맞추고, 의미 유사성을 의도적으로 조절하면 그 조건을 기록한다.
5. **허용 답안:** NFC 정규화, 앞뒤 공백 정리 뒤 문항별 별칭·방언·띄어쓰기 변형을 검토한다. 자유 응답에서 문맥에 맞는 동의어를 인정하되 부분 문자열·일괄 공백 삭제·편집거리만으로 정답 처리하지 않는다. 조사·활용형 허용은 과제 목적별로 정한다.
6. **검수 절차 [제안]:** 한국어 검수자 2인의 독립 정답 판정 → 이견 해결 → 고령자 소규모 사용성·친숙도 확인. 이는 표준화 연구가 아니며 표본 수나 성공률에 임상 기준이라는 이름을 붙이지 않는다.

## C. 균형 잡힌 최종 조합

아래 수량은 **초기 선별 목표**이며, 확보 완료된 앱 콘텐츠 수가 아니다. 고정 문항, 자극 수, 생성 규칙 수는 합산하지 않는다. 모든 영역을 한 회차에 다 넣거나 문항 수를 같게 맞추지 않는다.

### C1. 초기 자극·문항 풀 [개발 제안]

| 풀 | 원자료에서 확인한 수 | 초기 목표·선별 단위 |
|---|---|---|
| 사물 그림 | MP 500, CNT 60 | **고유 개념 120개 목표**: MP 약100 + CNT 생활 자극 약20. 중복·불친숙·저해상도 제외 시 숫자를 억지로 맞추지 않음. 같은 개념이라도 서로 다른 그림의 명명 규준은 복사하지 않음 |
| 한국어 어휘 | KRD 약5만 항목 | 명사120·동사24·형용사16 등 **160개 목표**. 그림 개념과 겹쳐도 별도 새 활동으로 세지 않음. KN14·KN15 수치는 허가 범위 내 연결하며 없으면 결측으로 둠 |
| 의미 문항 | 사전·그림·규준은 문항은행이 아님 | 범주24·기능/속성24·관계유추16을 자체 작성·검수. OpenTriviaQA 사실 문항은 별도 **20개 이내 보조 목표**. 상업 허가 전 ANA 번역 문항은 출시 풀에서 제외 |
| 학습 에피소드 | 원자료에서 이 구성은 제공되지 않음 | 재인 목록24세트, 짝/위치24세트, 학습순서12세트를 우선 설계. 이는 조합 수의 목표이며 독립적인 규칙 수가 아님. 검사 목록·훈련 목표·오답의 중복을 검사 |
| 문장·장면·이야기 | SBC 한국어40편, HR 장면1종 | SBC에서 권리·문화·성인 표현이 적합한 **6~8편** 선별, 문장 이해24문항. 그림 설명용 성인 장면은 **6종 신규 제작 목표**; HR은 권리 확인 전 대체물로 계산하지 않음 |
| 생성형 과제 | PEBL·JSP·STP 코드 | 회전·격자재구성·Net·계획·전환·억제/지속·탐색·기호대응·선택반응·분할주의를 각각 별도 규칙으로 관리. 각 규칙의 입문·다음 수준에서 QA 시드20개씩 목표. 시드 수를 검증된 문항 수로 부르지 않음 |

### C2. 7개 영역의 활동 구성·매핑과 한계

| 주영역 | 함께 사용할 부분·활동 | 보조 요구·해석 한계 |
|---|---|---|
| 시공간 | 기존 PEBL 회전·행렬 회전, 모델을 보며 격자 재구성, STP Net 연결 복원 | 시지각·손가락 조작·집행 추론도 관여. 모델을 계속 보여주는 재구성과 가린 뒤 위치 회상은 구분 |
| 집행 | PEBL TOL 규칙으로 계획, Switcher 기반 명시 규칙 전환, Go/No-Go 반응 억제 | 계획에는 공간, 전환에는 규칙 이해·작업기억, 억제에는 주의가 필요. 하나의 점수로 ‘집행 결핍’ 확정 불가 |
| 언어 | MP/CNT 명명, KRD 동사·용례로 문장 역할 이해, 자체 성인 장면 설명·문장 표현 | 명명은 의미·시지각, 문장 이해는 읽기·작업기억, 말하기는 청각·구음·인식기 성능 영향. 선택형 답은 표현 능력과 동등하지 않음 |
| 의미 기억 | KRD·MP 범주 분류, 도구–기능·속성 연결, 허가된 유추 또는 독자적 한국어 유추, OTQ 생활 지식 소량 | 기존에 알던 지식 인출이 핵심. 최근 학습 목록을 맞힌 수행과 분리. 범주 경계가 모호한 항목은 복수 허용 또는 제외 |
| 일화 기억 | MP/KRD 새 학습 후 재인, 짝·물건–위치 연합, 학습한 순서, SBC 각색 이야기 세부·순서 회상 | 학습량·유지 시간·단서·언어 이해가 관여. 이야기 내용이 보이면 이해 과제다. 상식으로 추측 가능한 질문만으로 회상을 채점하지 않음 |
| 처리 속도 | PEBL 기호–숫자 대응의 자체 기호, JSP 큰 버튼 선택 반응·단순 비교 | 정확한 시행의 시간과 정답률을 따로 저장. 시력·운동·단말 지연과 탐색·규칙 기억이 혼합됨. 순수 속도 척도라고 단정하지 않음 |
| 주의 | JSP/PEBL 시각 탐색(선택), 억제 과제의 연속 감시 구간(지속), 두 시각 흐름 동시 감시(분할·신규 설계) | 억제와 지속은 같은 과제군의 조건으로 묶어 중복 유형 수를 부풀리지 않음. 분할주의 신규 구성은 단일 흐름 대조·독립 사용성 확인이 필요 |

**겹침 선택:** 그림은 MP를 기본으로 하고 CNT의 생활 그림 일부만 보완한다. 두 한국어 범주 연구는 그림을 대체하는 자료가 아니라 단어·범주 선별 근거다. 탐색·반응 과제는 PEBL·JSP 두 복사본을 만들지 않고 하나의 Flutter 실행기에서 공통 기록 형식으로 구현한다. 계획은 TOL을 먼저 사용하고 Fifteen은 이후 확장한다. Net은 관계 연결 활동을 추가할 때만 채택한다. Trivia로 언어·기억·집행 영역을 대신 채우지 않는다.

**남는 공백:** 한국 고령자용 Flutter 수정판 난이도·재검사 규준, 검증된 한국어 비단어·연상 목록, 자동 채점 가능한 연결 발화, 성인용 새 장면·충분한 이야기 동등형, 분할주의 터치 버전은 별도 개발·검증이 필요하다. 청각적 기억·청각 분할주의는 초기 필수 경로에서 제외하므로 청각 양식의 다양성은 남는 확장 과제다.

### C3. 약 15분 회차 [개발 제안]

예: 준비·안내1분 → 새 그림/짝 학습1.5분 → 시공간2분 → 개인 보강 활동3분 → 다른 영역 활동2분 → 회상2분 → 피드백·휴식 여유3.5분 = 예상15분. 실제 유지 지연은 학습 종료부터 회상 시작까지 별도 기록한다. 유형별 안내 속도·단서·응답 시간을 반영하여 예상 길이를 갱신하며 강제 종료하지 않는다.

회차당 서로 다른 규칙4~5개를 우선 구성하고 여러 회차에 걸쳐 7영역을 순환한다. 보강 신호는 특정 활동 비중을 늘리는 데만 쓰고 다른 영역을 배제하지 않는다. 미평가는 부족 점수0으로 바꾸지 않는다. 자동 조절은 **활동·입력 방식·조건별 정확도, 단서 사용, 중단, 시간 기록**에 기초한다. 기록이 적으면 유지하고, 안정적으로 수행하면 한 매개변수만 조금 바꾼다. 낮은 수행이 나오면 안내 이해·시각·터치 부담을 먼저 확인한다. 임상 절단점이나 근거 없는 고정 성공률 기준은 제시하지 않는다.

### C4. 생성·난이도·모바일 구현 원칙

- **검증 수준:** 아래 입문 숫자는 전부 개발 제안이다. 원본에 조절 옵션·난이도 이름이 있다는 것과 한국 고령자에게 검증된 난이도라는 것은 다르다. 사전의 학습자 등급·명명 일치율·친숙도·단어 빈도도 앱 난이도의 동의어가 아니다.
- **정답·도달 가능성:** TOL은 용량·최상단 이동 규칙을 적용한 BFS로 시작–목표 도달과 최단거리를 확인할 수 있다. Net은 모든 셀 연결·경계·루프·상호 연결을 판정하고, 작은 보드는 해 개수도 확인한다. Fifteen은 목표에서 합법적 이동으로 섞어 도달성을 보장하되 섞은 횟수를 최단거리로 쓰지 않는다. 작은 보드는 BFS로 거리 확인 가능하다.
- **시각 생성:** 회전·거울상 문제에서 대칭 때문에 두 선택지가 같아지지 않는지 회전 정규형과 반사 정규형을 비교한다. 탐색은 목표 개수·겹침·화면 밖·터치 영역 크기를 검사한다. 유형·시드·파라미터·정답판정 버전·내용 해시를 저장해 중복과 재현을 관리한다.
- **무제한 일반 문제:** 분류·기억 응답·퍼즐 등 일반 문제는 제한시간 없이 진행한다. 속도를 기록하더라도 느린 정답은 정답이다. 기억 항목의 학습 제시시간과 응답 제한시간은 구분한다.
- **시간 과제:** 예를 들어 자극1,200ms·응답 창3,000ms는 서로 다른 값이다. 창 안의2,800ms 정답은 정답이다. 창 종료 뒤 무응답은 `omission`으로 보존하고 선택 오답과 합치지 않는다. 마감 뒤 별도 확인 응답을 받으면 원래 시행과 분리한다. 자극은 이미 가렸지만 응답 창은 남은 경우를 지원해야 한다. JSP 공식 플러그인도 이 두 시간을 별도 설정한다.[JSP-TIME]
- **원본 길이:** PEBL PCPT 설명은 약14분·360문자다. 이를 그대로 15분 프로그램의 한 활동으로 넣지 않는다. 짧게 바꾸면 독자 훈련 변형이며 원본 검사 규준을 적용할 수 없다.[PEBL-PCPT]
- **터치 이식:** 키보드보다 손가락 이동·가림·오터치가 생기고 실물 블록의 깊이·촉각 단서가 사라진다. 예를 들어 ‘F/J’를 큰 좌우 버튼으로 바꾸면 같은 운동 요구가 아니다. 키보드·터치·음성 결과를 한 규준으로 합치지 않는다. JSP 터치 확장도 키 입력을 흉내 내는 도구이며 동일한 심리측정을 보증하지 않는다.[JSP-TOUCH]
- **접근성:** Flutter 공식 권고인48×48 이상의 터치 영역, 충분한 대비, 큰 글씨 배율, TalkBack·VoiceOver 확인을 적용한다. 앱의 입문 버튼은 이보다 여유 있게 설계할 수 있다. 색만 정답 단서로 쓰지 말고 모양·위치·문자와 중복한다. 색 판단 자체가 핵심이면 색각 대체 모드를 별도 조건으로 기록한다. 드래그 대신 ‘대상 선택→위치 선택’, 되돌리기, 휴식을 제공한다. 큰 글씨에서 보기가 잘리면 난이도 문제가 아니라 UI 결함이다.[FLUTTER]
- **기억 접근성:** 화면 읽기 대체 설명에 목표 이름·위치를 그대로 노출하면 과제 양식이 바뀐다. 시각 자극을 듣기 자극으로 바꾼 접근성 모드는 별도 양식·기록으로 다룬다. 음성 안내는 다시 듣기 가능하게 하되 청력 검사를 인지 과제와 혼동하지 않는다.
- **말하기:** 무료 외부 API나 실시간 번역을 필수로 하지 않는다. 자유 명명·설명은 직접 말한 뒤 정답·내용 단서를 확인하거나 검수자가 확인하는 경로를 둔다. 음성 인식 실패를 인지 오답으로 처리하지 않는다. 검증 전에는 자유 발화 점수로 자동 난이도를 올리지 않는다.

## D. 대표 활동 예시

**실제 원자료 예시:** MP Code1의 한국어 Modal Response는 ‘쥐’, Modal Response Percentage는81.33333333, Familiarity는65.12다. 명명 비율의 분모는 논문 정의상 ‘모름’·특이 반응을 제외한 유효 응답이며 전체78명을 그대로 분모로 삼지 않는다. 이는 원자료 측정값이며 ‘앱 난이도65’라는 뜻이 아니다. 그림파일은 원본 ZIP의 `PICTURE_1.png`에 대응한다. 아래 명명 문항에서는 이 항목을 예로 사용하되 다른 허용 이름은 별도 검수한다.

**그 외 아래 자극·정답·숫자는 모두 직접 만든 설명용 예시**다. 원검사 문항·이야기 원문을 복제한 것이 아니며, 실제 앱 배포용 제작·검수 완료본도 아니다. 입문→다음은 모두 개발 제안이다.

| 활동 유형 | 사용자 안내·자극·응답 방식 | 정답·판정 | 입문 → 다음 수준 |
|---|---|---|---|
| 1. 도형 회전 | “돌려 놓았을 때 같은 모양을 골라 주세요.” 비대칭5칸 도형과90도 회전/거울상 보기2개를 터치 | 회전으로 일치하는 것. 대칭·보기 중복 검사 필요 | 단순 도형·2보기 → 칸 수·회전각·보기3~4개 증가 |
| 2. 보이는 격자 재구성 | “왼쪽 모양을 보며 오른쪽 칸을 채워 주세요.” 목표2×2의 표시칸2개를 보면서 터치 | 선택 칸 집합이 목표와 일치 | 2×2·2칸 → 3×3·3~4칸. 기억 과제로 부르지 않음 |
| 3. Net 연결 복원 | “선을 돌려 모든 칸을 하나로 이어 주세요.” 2×2에서 한 꺾인 타일만 회전, 탭으로90도 회전 | 경계 밖 연결 없이 모두 연결, 순환 없음, 양쪽 선 연결 일치 | 다른 타일 고정·한 타일 조작 → 3×3·고정 단서 감소 |
| 4. 기둥 계획 | “위 공만 하나씩 옮겨 목표처럼 만들어 주세요.” 용량 A3/B2/C1, 아래→위 시작 A[1,3]/B[]/C[2], 목표 A[1]/B[2,3]/C[]. 공·기둥 순서로 터치 | 2를 C→B, 3을 A→B면2이동. 다른 합법 경로도 목표 도달이면 성공, 추가 이동은 별도 기록 | 최단2이동·용량 표시 → 최단3~4이동·힌트 감소 |
| 5. 규칙 전환 | “지금 안내된 규칙으로 골라 주세요.” ‘모양’이면 원/삼각형, ‘개수’이면1/2. 규칙이 바뀐 뒤 큰2버튼 | 매 시행 현재 규칙에 맞는 반응 | 규칙 항상 표시·긴 반복구간 → 전환 빈도 증가. 최저 수준에도 실제 전환 포함 |
| 6. 억제·지속 감시 | “원일 때 누르고, 삼각형일 때는 기다려 주세요.” 연속 도형과 큰 응답 버튼 | Go의 정반응·지연, No-Go의 억제·잘못 누름, 미응답을 각각 기록 | 두 종류 모두 있는 짧고 느린 구간 → 길이·방해 자극 증가. 색만 바꾼 새 유형 아님 |
| 7. 그림 이름대기 | “그림의 이름을 말씀해 주세요.” MP Code1을 보여주고 말한 뒤 정답 확인 | 원자료 대표명 ‘쥐’. 생쥐 등 허용 범위는 별도 검수; 선택형으로 바꾸면 인출과 다른 조건 | 익숙한 그림·의미 단서 → 단서 감소. 자유 발화 자동채점은 초기 보류 |
| 8. 문장 역할 이해 | “꽃을 받은 사람을 골라 주세요.” “아들이 어머니에게 꽃을 건넵니다.” 다음 어머니/아들 버튼 | 어머니 | 한 문장·2역할 → 두 문장·3역할·역할이 바뀐 보기 |
| 9. 장면 설명·표현 | “이 장면에서 누가 무엇을 하는지 말씀해 주세요.” 자체 제작한 성인 생활 장면, 예: 사람이 컵으로 물 마심 | 하나의 문장만 정답으로 강요하지 않음. 인물·대상·행동 등 의미 단위 확인; 조사가 달라도 뜻이 맞으면 허용 | 한 행동·질문 단서 → 여러 행동·관계 설명. 자기 확인과 자동 점수를 구분 |
| 10. 범주 분류 | “과일은 과일 바구니에, 탈것은 탈것 바구니에 넣어 주세요.” 사과·버스 카드, 카드→바구니 터치 | 사과→과일, 버스→탈것 | 두 카드·두 명확한 범주 → 여러 카드·유사 범주. 애매한 식물학/식생활 경계 항목 제외 |
| 11. 기능·생활 지식 | “국을 떠먹을 때 쓰는 도구를 골라 주세요.” 숟가락/빗/달력 버튼 | 숟가락. 자유 답이라면 국자 등도 질문 의도에 따라 허용 검토 | 구체적 기능·2~3보기 → 가까운 기능의 방해 보기. Trivia는 이 보조군의 소재 |
| 12. 관계 유추 | “발과 신발의 관계처럼, 손과 짝이 되는 것을 골라 주세요.” 장갑/우산/의자 | 장갑: 신체 부위에 착용하는 물건의 관계 | 구체적 관계·2보기 → 유사 관계·3~4보기. 원 ANA 문항이 아닌 자체 예시 |
| 13. 학습 후 재인 | “아까 보신 것을 골라 주세요.” 우산·배추·시계를 학습, 가린 뒤 우산/망치/기차를 제시 | 해당 에피소드 학습 항목인 우산. 학습 때 없던 항목은 미학습으로 관리 | 3개 학습·간격 짧게 → 4~5개·다른 활동 뒤 회상. 단어/그림 변경은 같은 재인군 |
| 14. 연합 기억 | “아까 어떤 것끼리 함께 있었나요?” 우산–컵, 열쇠–책을 학습·가린 뒤 우산의 짝을 컵/책 중 선택. 확장 시 사물–위치 연결 | 컵. 우산과 컵을 각각 알아보는 것과 짝을 기억하는 것을 구별 | 2쌍·서로 다른 범주 → 3쌍·단서 축소. 위치형은 연합군 안의 별도 조건 |
| 15. 학습 순서 기억 | “아까 나온 순서로 골라 주세요.” 열쇠→컵→사과를 보여주고 가린 뒤 카드 순서 지정 | 그 에피소드 순서. 생활 상식으로 추정하는 순서가 아님 | 3항목 → 4항목·다른 활동 후. 즉시 Corsi는 작업기억 조건으로 별도 기록 |
| 16. 이야기 회상 | “읽은 이야기를 떠올려 골라 주세요.” “영희 씨는 화요일에 시장에 갔습니다. 배추를 사서 파란 가방에 담았습니다.”를 가린 뒤 가방색 질문 | 파란색. 실제 내용에 있는 사실만 채점하고 의미가 같은 표현 허용 | 2문장·1세부 → 4문장·여러 세부·순서, 실측 지연 증가. 이야기 보이면 이해 조건 |
| 17. 기호 대응 | “위의 표를 보면서 기호에 맞는 숫자를 눌러 주세요.” 대응표 원=1, 삼각형=2, 네모=3, 목표 삼각형 | 2. 정확도와 정답 시행 반응시간을 따로 저장 | 표 항상 표시·3쌍 → 4~5쌍. 표를 없애면 기억 요구가 달라진 조건 |
| 18. 선택 반응 | “왼쪽 화살표면 왼쪽, 오른쪽이면 오른쪽을 눌러 주세요.” 한 화살표·고정 큰 버튼 | 표시 방향. 충분히 늦어도 올바르면 정답, 시간은 따로 기록 | 2방향·충분한 간격 → 예측하기 어려운 간격·선택수 증가. 운동·기기 지연 혼합 |
| 19. 시각 탐색 | “표시된 목표 도형이 있으면 ‘있어요’를 눌러 주세요.” 보기 도형·탐색 배열4개·있어요/없어요 버튼 | 실제 목표 존재 여부. 목표 없는 시행도 포함 | 모양 차이가 큰4자극 → 8자극·유사 방해 자극. 직접 위치 터치는 다른 운동 조건 |
| 20. 분할 주의 | “왼쪽 줄의 원과 오른쪽 줄의 삼각형을 함께 살펴 주세요.” 두 시각 흐름과 왼쪽/오른쪽 큰 버튼 | 각각의 흐름에 정한 목표 발생에 반응. 목표 빈도·창·겹침을 사전 검증 | 각 흐름을 따로 연습 후 느린 두 흐름·동시 목표 없음 → 독립 속도·겹침 증가. **신규 설계·효과 미검증** |

## E. 공통 JSON 구조와 가져오기

아래 개발 데이터 부록에는 JSON Schema, 실제 MP 항목의 예시, 14개 source 등록부, 시행 기록 예시를 넣었다. 그림·단어·문항·학습 에피소드·생성 템플릿을 구별하고, `source_measurements`와 `app_estimates`를 분리한다. 예시의 그림 경로는 앱에서 사용할 제안 경로이며 그림 자체를 동봉한 것은 아니다.

```json
{
  "id": "train_mp_v9_1_naming_ko_001",
  "source_id": "MP",
  "activity_type": "picture_naming",
  "domains": {
    "primary": "language",
    "secondary": ["semantic_memory", "visuospatial"],
    "mapping_basis": "개념·어휘 인출이 중심이며 시지각과 의미 접근도 필요",
    "mapping_limitations": ["이 점수 하나로 언어 결핍을 확정할 수 없음"]
  },
  "skills": ["lexical_retrieval", "object_naming"],
  "language": "ko-KR",
  "stimulus": {
    "source_item_id": "1",
    "image_asset": "assets/multipic/PICTURE_1.png",
    "instruction": "그림의 이름을 말씀해 주세요.",
    "usage_scope": "training_only"
  },
  "response_type": "spoken_self_check",
  "answer": {
    "canonical": "쥐",
    "accepted_forms": ["쥐"],
    "accepted_forms_review": "pending",
    "normalization": ["NFC", "trim"]
  },
  "difficulty_parameters": {
    "basis": "developer_proposed",
    "semantic_cue": false,
    "response_deadline_ms": null
  },
  "estimated_duration": {"seconds": 60, "basis": "developer_budget", "hard_limit": false},
  "source_url": "https://doi.org/10.6084/m9.figshare.19328939.v9",
  "license": {
    "spdx": "CC-BY-4.0",
    "url": "https://creativecommons.org/licenses/by/4.0/",
    "commercial_status": "allowed_with_conditions",
    "components": ["image", "norms"],
    "conditions": ["attribution", "license_link", "indicate_changes"]
  },
  "attribution": {"source_title": "MultiPic: Multilingual Picture Database", "creator": "Jon Andoni Duñabeitia and contributors", "changes": "한국어 앱 안내 추가; 그림 변경 없음"},
  "version": {"source": "9", "content": "0.1.0", "scoring": "self-check-0.1.0"},
  "translation_status": {"classification": "①", "status": "native_ko_source", "answer_collisions_checked": false},
  "review_status": {"source_verified": true, "license_verified": true, "korean_review": "pending", "older_adult_pilot": "not_started", "release": "blocked_pending_review"},
  "source_measurements": [
    {"name": "modal_name_agreement", "value": 81.33333333, "unit": "percent", "raw_column": "Modal Response Percentage", "population": "Korean respondents", "age_group": "unconfirmed", "source_item_id": "1", "source_version": "9"},
    {"name": "familiarity", "value": 65.12, "raw_value": "65,12", "scale_min": 0, "scale_max": 100, "direction": "higher_more_familiar", "population": "Korean respondents", "age_group": "unconfirmed", "source_item_id": "1", "source_version": "9"}
  ],
  "app_estimates": {"difficulty": null, "success_rate": null, "attempt_count": 0, "adaptive_eligible": false, "basis": "not_yet_piloted"}
}
```

가져오기 때 지킬 항목:

- **출처 규준:** 항목·언어·표본·연령·측정 정의·척도 범위·방향·결측·버전을 보존한다. KN14의 전형성은1=비전형/7=전형, KN15는1=전형/7=비전형으로 방향이 반대다. 두 논문의 부록 z점수도 원래 방향과 범주 내 표준화라는 의미를 유지한다. 단어 친숙도를 다른 그림의 명명 규준으로 옮기지 않는다.
- **앱 추정치:** 파일럿 성공률·추정 소요시간·난이도·시행 수는 `app_estimates` 또는 익명 사용자별 별도 결과 테이블에 둔다. 규준 컬럼을 갱신하여 덮어쓰지 않는다. 추정 근거와 대상 집단·시점을 적는다.
- **시행 기록:** `correctness`, `response_status`, `rt_ms`, `stimulus_onset`, `stimulus_offset`, `response_window_end`, `cue_used`, `modality`, `device_timing_flags` 등을 분리한다. 무응답·중단·인식 실패는 관측된 오답과 다른 상태다.
- **에피소드:** `study_item_ids`, `study_concept_ids`, `lure_item_ids`, `retention_interval_actual_ms`, 중간 활동, 재노출 여부를 기록한다. 허용 답안 집합이 학습·미학습 양쪽에 걸치는지 검사한다.
- **생성기:** `template_id`, `template_version`, `seed`, `parameters`, `solver_version`, `solution_count`(확인 가능한 경우), `content_hash`를 보존한다. 코드 라이선스와 생성 결과·외부 자극 라이선스를 별도로 기록한다.
- **전처리:** MultiPic CSV는 세미콜론 구분·소수점 쉼표를 확인했다. `65,12`를6512로 읽지 않도록 파싱한다. OTQ 일부 파일의 인코딩을 확인하고 자동 치환으로 한글·문자 깨짐을 숨기지 않는다.

## 실행 순서

**우선 확보할 자료:** MP 그림500·한국어 규준500행, KRD 텍스트 전체 파일에서 선별분, JSP MIT 코드·공식 예제, STP의 Net 생성 코드, 기존 PEBL 과제별 파일·권리 메모. 이어 CNT Fig.1 생활 그림 일부와 작품별 CC 조건이 확인된 SBC6~8편을 선정한다.

**허가 확인이 필요한 자료:** KN14·KN15와 relbert ANA, ARA는 **상업 허가 필요**. KLP 데이터·HR 앱용 원본은 **미확인**. PEBL은 GPL을 지키는 배포 경로를 결정하고, KRD 멀티미디어·SBC 각 작품·외부 예제 자산은 파일별 조건을 확인한다. CC BY-SA 콘텐츠를 사용한다고 앱 코드 전체가 자동으로 같은 라이선스가 된다고 단정하지 않으며, 번역·각색한 콘텐츠의 조건을 정확히 따른다.

**한국어 재설계가 필요한 활동:** 단어/비단어 판단, 영어 연상 목록, 단어·짝 기억 목록, 한국어 허용 답안 사전, 문장 역할 이해·표현, 한국 생활 이야기 세부·순서 질문, 유추 관계 문항·오답, 고령자용 분할주의 시행. 색 이름 Stroop을 유지하려면 한국어 읽기·색각 조건을 다시 설계하고, 초기에는 비언어 억제·전환 과제로 대체할 수 있다.

## 확인한 주요 출처

- [MP] [MultiPic 논문](https://pmc.ncbi.nlm.nih.gov/articles/PMC9304413/), [v9 기관 기록](https://portalinvestigacion.nebrija.com/documentos/668fc48cb9e7c03b01be0c65), [Figshare API](https://api.figshare.com/v2/articles/19328939).
- [CNT] [Hwang 외 2021, PLOS ONE](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0247118), Fig.1·S1 Dataset·S1 Appendix.
- [KN14] [Sung 외 2014 공식 PDF](https://www.e-csd.org/upload/csd-19-2-213.pdf), [기관 기록](https://pure.ewha.ac.kr/en/publications/production-frequency-semantic-typicality-and-familiarity-of-noun-/).
- [KN15] [Kim 외 2015 공식 논문](https://www.e-csd.org/journal/view.php?doi=10.12963/csd.15267), [공식 PDF](https://www.e-csd.org/upload/csd-20-4-559.pdf).
- [KRD] [저작권](https://krdict.korean.go.kr/kor/kboardPolicy/copyRightTermsInfo), [다운로드](https://krdict.korean.go.kr/download/downloadPopup), [API](https://krdict.korean.go.kr/kor/openApi/openApiInfo).
- [SBC] [한국어 목록](https://www.storybookscanada.ca/stories/ko/), [원자료 경로](https://www.storybookscanada.ca/about/source/), [0294 권리·저자 표시](https://www.storybookscanada.ca/stories/ko/0294/).
- [PEBL] [저자 저장소](https://github.com/stmueller/pebl), [COPYING](https://github.com/stmueller/pebl/blob/main/COPYING).
- [PEBL-CORSI] [개별 과제 설명](https://github.com/stmueller/pebl/blob/main/battery/corsi/corsi.pbl.about.txt).
- [PEBL-PCPT] [개별 과제 설명](https://github.com/stmueller/pebl/blob/main/battery/pcpt/pcpt.pbl.about.txt).
- [JSP] [공식 MIT](https://www.jspsych.org/latest/about/license/), [시각 탐색](https://www.jspsych.org/latest/plugins/visual-search-circle/), [반응 과제 예제](https://www.jspsych.org/latest/tutorials/rt-task/).
- [JSP-TIME] [자극·응답 시간 매개변수](https://www.jspsych.org/v8/plugins/html-button-response/), [시간 정확도](https://www.jspsych.org/latest/overview/timing-accuracy/).
- [JSP-TOUCH] [Strittmatter 외 2024 논문](https://pmc.ncbi.nlm.nih.gov/articles/PMC11549123/).
- [STP] [공식 배포](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/), [MIT](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/licence.html), [Net](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/net.html), [Fifteen](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/fifteen.html), [Pattern](https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/pattern.html).
- [ANA] [relbert 데이터 카드](https://huggingface.co/datasets/relbert/analogy_questions), [저자 안내](https://github.com/asahi417/AnalogyTools).
- [OTQ] [저장소](https://github.com/uberspot/OpenTriviaQA), [라이선스 원문](https://github.com/uberspot/OpenTriviaQA/blob/master/LICENSE).
- [KLP] [공식 논문·PDF 입구](https://www.accesson.kr/cogpsych/v.29/4/395/17692).
- [HR] [Lee 외 2024 공식 논문](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/full), Fig.3·Data availability·Copyright.
- [ARA] [공식 이용 조건](https://arasaac.org/terms-of-use), [공식 다운로드 설명](https://aulaabierta.arasaac.org/en/signage-of-public-spaces-and-services-with-arasaac-pictograms).
- [FLUTTER] [공식 접근성 문서](https://docs.flutter.dev/ui/accessibility).
- [라이선스 원문] [CC BY4.0](https://creativecommons.org/licenses/by/4.0/legalcode.en), [CC BY-SA2.0 KR](https://creativecommons.org/licenses/by-sa/2.0/kr/legalcode), [CC BY-SA4.0](https://creativecommons.org/licenses/by-sa/4.0/legalcode.en), [CC BY-NC3.0](https://creativecommons.org/licenses/by-nc/3.0/legalcode).

검증 이력: MP CSV·그림 ZIP의 항목 수와 한국어 표본 컬럼 확인, CNT 그림·ZIP 목차·부록 확인, 국내 규준 PDF 본문·부록·권리 표시 확인, KRD 전체 JSON 다운로드 응답 확인, OTQ ZIP 표식 집계, PEBL 개별 과제 설명·저장소 경로 확인. 다운로드 가능한 모든 문항을 한국어 고령자용으로 검수한 조사는 아니다.


---

## 개발 데이터 부록: JSON Schema·예시·출처 등록부

다음 JSON은 이 문서만으로 가져오기 설계를 읽을 수 있도록 포함한 원본 설계안이다. `content_schema`는 콘텐츠 레코드 구조, `content_example`은 실제 MultiPic 항목을 이용한 예시다. `generator_extension_example`과 `episode_extension_example`은 아직 생성·실행되지 않은 설명용 구조다. 원자료 그림 파일이나 전체 문항은행은 포함하지 않는다.

```json
{
  "design_version": "0.1.0",
  "research_date": "2026-10-30",
  "timezone": "Asia/Seoul",
  "notes": [
    "이 파일은 가져오기 설계안이며 전체 자극·문항·그림 묶음이 아닙니다.",
    "원자료 측정값과 앱 추정값은 분리합니다. 원자료의 결측값은 앱 추정치로 덮어쓰지 않습니다.",
    "KN14 전형성: 1 비전형적~7 전형적. KN15 전형성: 1 전형적~7 비전형적. z점수 역시 원 척도 방향과 범주 내 표준화 의미를 보존합니다.",
    "difficulty_parameters.basis에는 source_validated_for_population, source_configurable_parameter, developer_proposed 등을 구분합니다. 이 보고서의 입문값은 developer_proposed입니다.",
    "그림이 달라지면 같은 단어라도 명명 규준은 자동 이식하지 않습니다.",
    "미응답·중단·인식 실패는 관측된 오답과 구별합니다. 느린 정답은 정답입니다.",
    "자유 발화의 self-check는 검증된 자동 채점이 아니며 예시에서는 자동 난이도 조절에 사용하지 않습니다.",
    "라이선스는 코드·그림·텍스트·음성·규준 데이터별로 기록합니다. 출처 전체 라이선스가 미확인이면 null을 유지합니다.",
    "①~④는 언어·문항 적합성 분류이며 저작권 허가 판정과 별개입니다."
  ],
  "content_schema": {
    "$schema": "https://json-schema.org/draft/2020-12/schema",
    "title": "Cognitive health training content record, proposed schema v0.1",
    "type": "object",
    "required": [
      "id",
      "source_id",
      "activity_type",
      "domains",
      "skills",
      "language",
      "stimulus",
      "response_type",
      "difficulty_parameters",
      "estimated_duration",
      "source_url",
      "license",
      "attribution",
      "version",
      "translation_status",
      "review_status",
      "source_measurements",
      "app_estimates"
    ],
    "anyOf": [
      {
        "required": [
          "answer"
        ]
      },
      {
        "required": [
          "scoring_rule"
        ]
      }
    ],
    "properties": {
      "id": {
        "type": "string"
      },
      "source_id": {
        "type": "string"
      },
      "activity_type": {
        "type": "string"
      },
      "language": {
        "type": "string"
      },
      "response_type": {
        "type": "string"
      },
      "source_url": {
        "type": "string"
      },
      "stimulus": {
        "type": "object"
      },
      "difficulty_parameters": {
        "type": "object"
      },
      "license": {
        "type": "object"
      },
      "attribution": {
        "type": "object"
      },
      "version": {
        "type": "object"
      },
      "translation_status": {
        "type": "object"
      },
      "review_status": {
        "type": "object"
      },
      "app_estimates": {
        "type": "object"
      },
      "answer": {
        "type": "object"
      },
      "scoring_rule": {
        "type": "object"
      },
      "checksum": {
        "type": "object"
      },
      "generator": {
        "type": "object"
      },
      "episode": {
        "type": "object"
      },
      "domains": {
        "type": "object",
        "required": [
          "primary",
          "secondary",
          "mapping_basis",
          "mapping_limitations"
        ],
        "properties": {
          "primary": {
            "enum": [
              "visuospatial",
              "executive",
              "language",
              "semantic_memory",
              "episodic_memory",
              "processing_speed",
              "attention"
            ]
          },
          "secondary": {
            "type": "array",
            "items": {
              "enum": [
                "visuospatial",
                "executive",
                "language",
                "semantic_memory",
                "episodic_memory",
                "processing_speed",
                "attention"
              ]
            },
            "uniqueItems": true
          },
          "mapping_basis": {
            "type": "string"
          },
          "mapping_limitations": {
            "type": "array",
            "items": {
              "type": "string"
            }
          }
        },
        "additionalProperties": false
      },
      "skills": {
        "type": "array",
        "items": {
          "type": "string"
        },
        "minItems": 1,
        "uniqueItems": true
      },
      "estimated_duration": {
        "type": "object",
        "required": [
          "seconds",
          "basis",
          "hard_limit"
        ],
        "properties": {
          "seconds": {
            "type": "number",
            "minimum": 0
          },
          "basis": {
            "type": "string"
          },
          "hard_limit": {
            "type": "boolean"
          }
        },
        "additionalProperties": false
      },
      "source_measurements": {
        "type": "array",
        "items": {
          "type": "object",
          "required": [
            "name",
            "value",
            "population",
            "source_item_id",
            "source_version"
          ],
          "properties": {
            "name": {
              "type": "string"
            },
            "value": {
              "type": [
                "number",
                "string",
                "null"
              ]
            },
            "population": {
              "type": "string"
            },
            "age_group": {
              "type": [
                "string",
                "null"
              ]
            },
            "source_item_id": {
              "type": "string"
            },
            "source_version": {
              "type": "string"
            }
          },
          "additionalProperties": true
        }
      }
    },
    "additionalProperties": false
  },
  "content_example": {
    "id": "train_mp_v9_1_naming_ko_001",
    "source_id": "MP",
    "activity_type": "picture_naming",
    "domains": {
      "primary": "language",
      "secondary": [
        "semantic_memory",
        "visuospatial"
      ],
      "mapping_basis": "개념·어휘 인출이 중심이며 시지각과 의미 접근도 필요",
      "mapping_limitations": [
        "하나의 결과로 특정 능력의 결핍을 확정하지 않음"
      ]
    },
    "skills": [
      "lexical_retrieval",
      "object_naming"
    ],
    "language": "ko-KR",
    "stimulus": {
      "source_item_id": "1",
      "concept_id": "mp_concept_1",
      "image_asset": "assets/multipic/PICTURE_1.png",
      "asset_included_in_this_file": false,
      "instruction": "그림의 이름을 말씀해 주세요.",
      "usage_scope": "training_only"
    },
    "response_type": "spoken_self_check",
    "answer": {
      "canonical": "쥐",
      "accepted_forms": [
        "쥐"
      ],
      "accepted_forms_review": "pending",
      "normalization": [
        "NFC",
        "trim"
      ]
    },
    "difficulty_parameters": {
      "basis": "developer_proposed",
      "semantic_cue": false,
      "response_deadline_ms": null
    },
    "estimated_duration": {
      "seconds": 60,
      "basis": "developer_budget",
      "hard_limit": false
    },
    "source_url": "https://doi.org/10.6084/m9.figshare.19328939.v9",
    "license": {
      "spdx": "CC-BY-4.0",
      "url": "https://creativecommons.org/licenses/by/4.0/",
      "commercial_status": "allowed_with_conditions",
      "components": [
        "image",
        "norms"
      ],
      "conditions": [
        "attribution",
        "license_link",
        "indicate_changes"
      ]
    },
    "attribution": {
      "source_title": "MultiPic: Multilingual Picture Database",
      "creator": "Jon Andoni Duñabeitia and contributors",
      "changes": "한국어 앱 안내 추가; 그림 변경 없음"
    },
    "version": {
      "source": "9",
      "content": "0.1.0",
      "scoring": "self-check-0.1.0"
    },
    "checksum": {
      "source_csv_md5": "0cd0109aaab789b27c6d715419d7fef2"
    },
    "translation_status": {
      "classification": "①",
      "status": "native_ko_source",
      "answer_collisions_checked": false
    },
    "review_status": {
      "source_verified": true,
      "license_verified": true,
      "korean_review": "pending",
      "older_adult_pilot": "not_started",
      "clinical_validity_for_modified_app": "not_established",
      "release": "blocked_pending_review"
    },
    "source_measurements": [
      {
        "name": "number_of_responses",
        "raw_column": "Number of Responses",
        "value": 78,
        "population": "Korean respondents",
        "age_group": "unconfirmed",
        "source_item_id": "1",
        "source_version": "9"
      },
      {
        "name": "modal_name_agreement",
        "raw_column": "Modal Response Percentage",
        "value": 81.33333333,
        "unit": "percent",
        "denominator_definition": "valid responses excluding do-not-know and idiosyncratic responses, per source article",
        "scale_min": 0,
        "scale_max": 100,
        "population": "Korean respondents",
        "age_group": "unconfirmed",
        "source_item_id": "1",
        "source_version": "9"
      },
      {
        "name": "familiarity",
        "raw_column": "Familiarity",
        "raw_value": "65,12",
        "value": 65.12,
        "scale_min": 0,
        "scale_max": 100,
        "direction": "higher_more_familiar",
        "population": "Korean respondents",
        "age_group": "unconfirmed",
        "source_item_id": "1",
        "source_version": "9"
      },
      {
        "name": "naming_entropy_H",
        "raw_column": "H Statistic",
        "raw_value": "0,69444607",
        "value": 0.69444607,
        "direction": "higher_less_name_agreement",
        "population": "Korean respondents",
        "age_group": "unconfirmed",
        "source_item_id": "1",
        "source_version": "9"
      }
    ],
    "app_estimates": {
      "difficulty": null,
      "success_rate": null,
      "attempt_count": 0,
      "adaptive_eligible": false,
      "basis": "not_yet_piloted"
    }
  },
  "attempt_record_example": {
    "content_id": "train_mp_v9_1_naming_ko_001",
    "correctness": null,
    "response_status": "self_reported",
    "rt_ms": null,
    "stimulus_onset_monotonic_ms": null,
    "stimulus_offset_monotonic_ms": null,
    "response_window_end_monotonic_ms": null,
    "cue_used": false,
    "modality": "speech_self_check",
    "device_timing_flags": [],
    "excluded_from_adaptation": true,
    "reason": "unvalidated_free_speech_scoring"
  },
  "generator_extension_example": {
    "template_id": "net_small_training",
    "template_version": "proposed-0.1",
    "seed": null,
    "parameters": {
      "width": 2,
      "height": 2,
      "wrap": false
    },
    "solver_version": null,
    "solution_count": null,
    "content_hash": null,
    "validation_status": "not_generated_example_only"
  },
  "episode_extension_example": {
    "episode_id": null,
    "study_item_ids": [],
    "study_concept_ids": [],
    "lure_item_ids": [],
    "lure_concept_ids": [],
    "retention_interval_actual_ms": null,
    "intervening_activity_ids": [],
    "reexposure_flags": [],
    "validation_rules": [
      "study and lure concept sets must be disjoint for old/new recognition",
      "record actual interval, including interruption flags",
      "do not mix screening item pool with training item pool"
    ]
  },
  "sources": [
    {
      "source_id": "MP",
      "title": "MultiPic",
      "source_url": "https://doi.org/10.6084/m9.figshare.19328939.v9",
      "license": "CC-BY-4.0",
      "acquisition_status": "downloaded_and_inspected",
      "verified_scale": {
        "pictures": 500,
        "korean_rows": 500
      },
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "CNT",
      "title": "Korean Categorical Naming Test",
      "source_url": "https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0247118",
      "license": "CC-BY-4.0",
      "acquisition_status": "figure_zip_and_appendix_inspected",
      "verified_scale": {
        "pictures_in_montage": 60,
        "healthy_adults": 221
      },
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "KN14",
      "title": "Korean elderly noun norms, Sung et al. 2014",
      "source_url": "https://www.e-csd.org/upload/csd-19-2-213.pdf",
      "license": "CC-BY-NC-3.0",
      "acquisition_status": "pdf_inspected",
      "verified_scale": {
        "production_categories": 17,
        "rating_categories": 6,
        "production_participants": 45,
        "rating_participants": 78
      },
      "commercial_status": "commercial_permission_required",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "KN15",
      "title": "Korean noun category norms age 55-74, Kim et al. 2015",
      "source_url": "https://www.e-csd.org/upload/csd-20-4-559.pdf",
      "license": "CC-BY-NC-3.0",
      "acquisition_status": "pdf_inspected",
      "verified_scale": {
        "categories": 10,
        "production_participants": 220,
        "rating_participants": 216,
        "unique_participants": 401
      },
      "commercial_status": "commercial_permission_required",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "KRD",
      "title": "Korean Basic Dictionary text",
      "source_url": "https://krdict.korean.go.kr/kor/kboardPolicy/copyRightTermsInfo",
      "license": "CC-BY-SA-2.0-KR",
      "acquisition_status": "bulk_zip_header_and_policy_verified",
      "verified_scale": {
        "approximate_entries": 50000
      },
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "SBC",
      "title": "Storybooks Canada Korean",
      "source_url": "https://www.storybookscanada.ca/stories/ko/",
      "license": null,
      "acquisition_status": "korean_tree_and_sample_pdf_verified",
      "verified_scale": {
        "korean_stories": 40
      },
      "commercial_status": "per_item_check_required",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "PEBL",
      "title": "PEBL test battery",
      "source_url": "https://github.com/stmueller/pebl",
      "license": "GPL-2.0",
      "acquisition_status": "repository_tree_and_selected_task_descriptions_inspected",
      "verified_scale": {
        "task_count_official_lower_bound": 100
      },
      "commercial_status": "allowed_with_copyleft_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "JSP",
      "title": "jsPsych",
      "source_url": "https://www.jspsych.org/latest/about/license/",
      "license": "MIT",
      "acquisition_status": "official_docs_and_license_verified",
      "verified_scale": null,
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "STP",
      "title": "Simon Tatham Portable Puzzle Collection",
      "source_url": "https://www.chiark.greenend.org.uk/~sgtatham/puzzles/",
      "license": "MIT",
      "acquisition_status": "source_archive_and_net_functions_verified",
      "verified_scale": null,
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "ANA",
      "title": "relbert analogy_questions, conditional match to user source",
      "source_url": "https://huggingface.co/datasets/relbert/analogy_questions",
      "license": "CC-BY-NC-4.0",
      "acquisition_status": "dataset_card_verified_actual_user_version_unconfirmed",
      "verified_scale": null,
      "commercial_status": "commercial_permission_required",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "OTQ",
      "title": "OpenTriviaQA",
      "source_url": "https://github.com/uberspot/OpenTriviaQA",
      "license": "CC-BY-SA-4.0",
      "acquisition_status": "archive_and_license_verified",
      "verified_scale": {
        "category_files": 22,
        "question_markers_not_unique_valid_items": 49716
      },
      "commercial_status": "allowed_with_conditions",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "KLP",
      "title": "Korean Lexicon Project",
      "source_url": "https://www.accesson.kr/cogpsych/v.29/4/395/17692",
      "license": null,
      "acquisition_status": "paper_verified_current_data_download_unconfirmed",
      "verified_scale": {
        "words_paper_count": 30930,
        "nonwords_paper_count": 30930,
        "student_participants": 52
      },
      "commercial_status": "unconfirmed",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "HR",
      "title": "Han River picture description",
      "source_url": "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/full",
      "license": null,
      "acquisition_status": "article_figure_and_data_statement_verified",
      "verified_scale": {
        "scene_types": 1
      },
      "commercial_status": "unconfirmed_for_app_asset",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    },
    {
      "source_id": "ARA",
      "title": "ARASAAC",
      "source_url": "https://arasaac.org/terms-of-use",
      "license": "CC-BY-NC-SA version_per_asset",
      "acquisition_status": "official_terms_and_download_instructions_verified",
      "verified_scale": null,
      "commercial_status": "commercial_permission_required",
      "checked_at": "2026-10-30",
      "checked_timezone": "Asia/Seoul"
    }
  ]
}
```


---

## 실제 URL 전체 목록

기존 조사에서 사용한 URL을 중복 제거해 수록했다. 아래 URL은 단순한 링크 이름이 아니라 파일 안에 저장된 실제 주소다. 다운로드 경로와 라이선스 원문도 포함하며, 접근 실패·미확인·허가 필요 여부는 본문 설명을 따른다.

### URL-001: 논문 / MultiPic 논문

https://pmc.ncbi.nlm.nih.gov/articles/PMC9304413/

### URL-002: 저자 소속기관의 v9 기록 / v9 기관 기록

https://portalinvestigacion.nebrija.com/documentos/668fc48cb9e7c03b01be0c65

### URL-003: 그림 ZIP

https://ndownloader.figshare.com/files/34462376

### URL-004: CSV

https://ndownloader.figshare.com/files/61770304

### URL-005: XLSX

https://ndownloader.figshare.com/files/61770301

### URL-006: 공식 API 메타데이터 / Figshare API

https://api.figshare.com/v2/articles/19328939

### URL-007: PLOS 논문 / Hwang 외 2021, PLOS ONE

https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0247118

### URL-008: Fig.1 그림 PNG

https://journals.plos.org/plosone/article/figure/image?download=&id=10.1371/journal.pone.0247118.g001&size=large

### URL-009: 점수 데이터 ZIP

https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0247118.s003&type=supplementary

### URL-010: 부록 DOCX

https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0247118.s004&type=supplementary

### URL-011: 공식 소속기관 서지 / 기관 기록

https://pure.ewha.ac.kr/en/publications/production-frequency-semantic-typicality-and-familiarity-of-noun-/

### URL-012: PDF / Sung 외 2014 공식 PDF

https://www.e-csd.org/upload/csd-19-2-213.pdf

### URL-013: 공식 논문 / Kim 외 2015 공식 논문

https://www.e-csd.org/journal/view.php?doi=10.12963/csd.15267

### URL-014: PDF / 공식 PDF

https://www.e-csd.org/upload/csd-20-4-559.pdf

### URL-015: 공식 사이트

https://krdict.korean.go.kr/kor/mainAction

### URL-016: 전체 다운로드 안내 / 다운로드

https://krdict.korean.go.kr/download/downloadPopup

### URL-017: 2026-10 JSON ZIP

https://krdict.korean.go.kr/dicBatchDownload?seq=220

### URL-018: XML ZIP

https://krdict.korean.go.kr/dicBatchDownload?seq=219

### URL-019: 저작권 정책 / 저작권

https://krdict.korean.go.kr/kor/kboardPolicy/copyRightTermsInfo

### URL-020: API 문서 / API

https://krdict.korean.go.kr/kor/openApi/openApiInfo

### URL-021: 한국어 40편 목록 / 한국어 목록

https://www.storybookscanada.ca/stories/ko/

### URL-022: 공식 원자료 경로 안내 / 원자료 경로

https://www.storybookscanada.ca/about/source/

### URL-023: 원문 저장소

https://github.com/global-asp/sbc-source

### URL-024: 한국어 PDF 예시

https://www.storybookscanada.ca/pdf/ko/ko-0294_grandma.pdf

### URL-025: 작품별 권리 예시 / 0294 권리·저자 표시

https://www.storybookscanada.ca/stories/ko/0294/

### URL-026: 공식 사이트

https://pebl.sourceforge.net/

### URL-027: 저자 저장소

https://github.com/stmueller/pebl

### URL-028: 소스 ZIP

https://github.com/stmueller/pebl/archive/refs/heads/main.zip

### URL-029: GPL 원문 / COPYING

https://github.com/stmueller/pebl/blob/main/COPYING

### URL-030: 공식 문서

https://www.jspsych.org/

### URL-031: MIT 원문 / 공식 MIT

https://www.jspsych.org/latest/about/license/

### URL-032: 소스 ZIP

https://github.com/jspsych/jsPsych/archive/refs/heads/main.zip

### URL-033: 터치 확장 논문·코드 경로 / Strittmatter 외 2024 논문

https://pmc.ncbi.nlm.nih.gov/articles/PMC11549123/

### URL-034: 공식 페이지 / 공식 배포

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/

### URL-035: 소스 tar.gz

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/puzzles.tar.gz

### URL-036: MIT 원문 / MIT

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/licence.html

### URL-037: Net

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/net.html

### URL-038: Fifteen

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/fifteen.html

### URL-039: Pattern

https://www.chiark.greenend.org.uk/~sgtatham/puzzles/doc/pattern.html

### URL-040: relbert 카드 / relbert 데이터 카드

https://huggingface.co/datasets/relbert/analogy_questions

### URL-041: 파일 탭

https://huggingface.co/datasets/relbert/analogy_questions/tree/main

### URL-042: 저자 자료 안내 / 저자 안내

https://github.com/asahi417/AnalogyTools

### URL-043: 저자 저장소 / 저장소

https://github.com/uberspot/OpenTriviaQA

### URL-044: ZIP

https://github.com/uberspot/OpenTriviaQA/archive/refs/heads/master.zip

### URL-045: LICENSE / 라이선스 원문

https://github.com/uberspot/OpenTriviaQA/blob/master/LICENSE

### URL-046: 공식 논문 / 공식 논문·PDF 입구

https://www.accesson.kr/cogpsych/v.29/4/395/17692

### URL-047: PDF

https://www.accesson.kr/cogpsych/assets/pdf/17692/journal-29-4-395.pdf

### URL-048: 2024 공식 논문 / Lee 외 2024 공식 논문

https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/full

### URL-049: PDF

https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2024.1334788/pdf

### URL-050: 공식 검색

https://arasaac.org/pictograms/search

### URL-051: 이용 조건 / 공식 이용 조건

https://arasaac.org/terms-of-use

### URL-052: 공식 다운로드 설명

https://aulaabierta.arasaac.org/en/signage-of-public-spaces-and-services-with-arasaac-pictograms

### URL-053: 개별 과제 설명

https://github.com/stmueller/pebl/blob/main/battery/corsi/corsi.pbl.about.txt

### URL-054: 개별 과제 설명

https://github.com/stmueller/pebl/blob/main/battery/pcpt/pcpt.pbl.about.txt

### URL-055: 시각 탐색

https://www.jspsych.org/latest/plugins/visual-search-circle/

### URL-056: 반응 과제 예제

https://www.jspsych.org/latest/tutorials/rt-task/

### URL-057: 자극·응답 시간 매개변수

https://www.jspsych.org/v8/plugins/html-button-response/

### URL-058: 시간 정확도

https://www.jspsych.org/latest/overview/timing-accuracy/

### URL-059: 공식 접근성 문서

https://docs.flutter.dev/ui/accessibility

### URL-060: CC BY4.0

https://creativecommons.org/licenses/by/4.0/legalcode.en

### URL-061: CC BY-SA2.0 KR

https://creativecommons.org/licenses/by-sa/2.0/kr/legalcode

### URL-062: CC BY-SA4.0

https://creativecommons.org/licenses/by-sa/4.0/legalcode.en

### URL-063: CC BY-NC3.0

https://creativecommons.org/licenses/by-nc/3.0/legalcode

