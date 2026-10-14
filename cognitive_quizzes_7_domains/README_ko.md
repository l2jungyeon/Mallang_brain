# 7개 인지 영역별 공개 퀴즈·수행 과제 다운로드 자료

## 실행 가능한 테스트 퀴즈

`demo/index.html`을 브라우저에서 열면 한국어로 7개 영역의 13개 과제를 체험할 수 있습니다. 설치 없이 실행하며 결과 JSON을 내려받을 수 있습니다. 구현 범위와 채점 방식은 [demo/README_ko.md](demo/README_ko.md)를 참고하세요.

확인·다운로드 날짜: 2026-10-02. 요청에서 중복된 집행 기능은 한 영역으로 묶었습니다.

7개 영역 모두에 관련 공개 콘텐츠가 있습니다. 다만 형식은 서로 다릅니다. **언어·지식 회상은 고정 객관식 문항**, **기억·처리 속도·주의집중은 학습/자극 제시 후 응답하는 수행 과제**가 중심입니다. 이 패키지는 원본 문항, 과제 소스, 자극과 규칙을 확보한 자료이며 앱용 퀴즈 화면이나 실행 프로그램 설치를 완료한 것은 아닙니다.

## 영역별 확인 결과

| 영역 | 확보한 콘텐츠 | 형식·범위 | 영역별 안내 |
|---|---|---|---|
| 시공간 능력 | PEBL Mental Rotation, Matrix Rotation, Corsi Blocks | 회전·공간 패턴·공간 순서 기억 3종 | `domains/visuospatial/` |
| 집행 기능 | Tower of London, Color Stroop, PEBL Go/No-Go; jsPsych Go/No-Go, Hearts and Flowers, Arrow Flanker | 계획·억제·간섭 통제 과제 6개 구현 | `domains/executive/` |
| 언어 능력 | Analogy Questions, PEBL Lexical Decision | 유추 9,672행; 단어 여부 판단 과제 | `domains/language/` |
| 장기 기억 | OpenTriviaQA | 일반 지식 객관식 49,716행, 의미 기억/기존 지식 회상용 | `domains/long_term_memory/` |
| 일화 기억 | PEBL Free Recall, Paired Associate Learning; jsPsych DRM False Memory | 학습 후 회상·재인 과제 3종 | `domains/episodic_memory/` |
| 처리 속도 | PEBL Simple RT, Choice RT, Digit Symbol | 자극 반응·부호 대응 과제 3종 | `domains/processing_speed/` |
| 주의집중력 | PEBL CPT, Vigilance; jsPsych Arrow Flanker, Spatial Cueing, Go/No-Go | 지속·선택적 주의 과제 5개 구현 | `domains/attention/` |

과제는 영역 사이에서 겹칩니다. 중복을 제거한 원본 구현은 **PEBL 14종 + jsPsych 5종 = 19종**입니다. 고정 문항은 두 데이터셋 합계 **59,388행**이며, 중복을 제거한 고유 문항 수를 뜻하지 않습니다.

**영역 분류는 원본 설명·과제 내용을 바탕으로 한 개발용 매핑입니다.** 원저자가 모든 파일에 7개 인지 영역의 임상적으로 검증된 라벨을 부여한 것은 아닙니다. 장기 기억에는 의미 기억과 일화 기억이 포함되므로 두 요청은 독립적인 능력 범주로 완전히 분리되지 않습니다. 이 자료에서는 장기 기억 항목을 의미 기억 중심으로 정리했습니다.

## 실제 파일 위치

- `sources/analogy_questions/dataset/`: 원본 JSON Lines. `stem`, 단어 쌍 보기 `choice`, 0 기반 정답 인덱스 `answer`를 유지했습니다.
- `sources/OpenTriviaQA/categories/`: 22개 원본 카테고리 파일. `#Q` 문제, `^` 정답 텍스트, A/B/C… 보기 형식입니다. 여러 줄로 된 문제도 있습니다.
- `sources/pebl/battery/`: 선정한 14개 과제의 `.pbl`, 기본 파라미터, 설명, 제공된 번역, 스크린샷과 자극 파일입니다. `media/`와 `pebl-lib/`의 공통 자료도 함께 있습니다.
- `sources/jspsych-timelines/packages/`: 선정한 5개 과제의 TypeScript 원본, 예제, 설명, 의존성 명세입니다. 실행에 필요한 jsPsych/npm 의존성은 설치하지 않았습니다.
- `stimuli/episodic_memory/drm_word_lists.json`: DRM 원본 코드의 12개 단어 목록(각 15개)과 12개 유인 단어를 그대로 추출한 읽기용 자료입니다. 보편적으로 고정된 정답표가 아니라 실험의 학습 조건에 따라 정답이 달라집니다.
- `domains/`: 7개 영역별 안내와 원본 경로 인덱스. 원본을 여러 영역에 복제하지 않고 `sources`에 한 번씩 보존했습니다.
- `domain_index.json`: 전체 영역별 자료 인덱스입니다. Flutter용 공통 Quiz 스키마가 아닙니다.

## 기억 과제를 사용할 때의 구분

- **지식 회상 퀴즈:** 이미 알고 있는 사실·개념을 답합니다. 지식 수준과 문화·교육 경험의 영향을 받으므로 장기 기억 능력의 임상적 측정으로 해석하지 않습니다.
- **일화 기억 과제:** 사용자에게 새로운 단어/단어쌍을 학습시킨 뒤 무엇을 봤는지 회상하거나 재인합니다. 개인의 실제 생활 경험을 묻는 자전적 기억 데이터는 확보한 것이 아닙니다.
- PEBL Free Recall 원본의 기본 회상 전 `delay`는 **1000ms**입니다. 이를 긴 지연 회상 검사나 장기 기억 검사라고 부르지 않습니다. 지연 회상 프로토콜을 쓰려면 간격·간섭 과제·채점 등을 별도로 설계하고 검증해야 합니다.
- Corsi는 공간 작업기억 과제입니다. 일화 기억 자료로 분류하지 않았습니다.
- DRM False Memory는 허위 기억·회상/재인 실험입니다. 고령 사용자용 기본 기억 퀴즈로 검수 없이 사용하기에 적합하다고 판단한 것은 아닙니다.

## 검사 결과와 한계

- 원본 **541개 파일**을 원격 Git blob과 대조했고 모두 일치했습니다. 파일별 SHA-256도 `reports/upstream_file_manifest.json`에 있습니다.
- Analogy 9,672행을 파싱했고 정답 인덱스 범위 오류는 없었습니다. 원본 카드의 9,136행 표기와 현재 원본 폴더 전체의 합계는 다릅니다.
- OpenTriviaQA 49,716행을 읽었습니다. 보기/정답의 정확한 텍스트 일치 등 구조 검수 대상은 26행이며, 동일한 문제·정답이 반복되는 추가 행은 443개입니다. 원본과 중복은 삭제하지 않았습니다. `reports/quiz_quality.json`에 파일·줄 번호를 기록했습니다.
- OpenTriviaQA에 UTF-8로 해석되지 않는 줄이 있습니다. 읽기 도구는 줄별 UTF-8 → CP1252 → Latin-1 순으로 해석합니다. 이는 추정 정책이며 원본 파일 바이트는 바꾸지 않았습니다. 이름·특수 문자의 의미 검수는 필요합니다.
- OpenTriviaQA의 파생 캐시 DB `util/trivia.db`는 원격 트리와 일치하지 않아 제외했습니다. 원문 카테고리 파일은 전부 확인·보존했습니다. 제외 내역은 `reports/exclusions.json`에 있습니다.
- 원본 코드의 모든 동적 실행 경로를 검증하거나 PEBL/jsPsych 런타임을 설치하지 않았습니다. 과제의 실행·반응시간 정확도와 기기별 차이는 구현 후 확인해야 합니다.
- 영어 중심 자료입니다. 한국어 번역, 사실 정답성·시의성, 고령 사용자 적합성, 난이도 검수는 하지 않았습니다. 생성된 과제 trial 수는 설정에 따라 달라지므로 고정 문항 수로 표기하지 않았습니다.
- 임상 규준 데이터셋이 아닙니다. 훈련 콘텐츠용으로 검토하며 퀴즈 점수를 MCI·치매 판정값으로 직접 해석하지 않습니다.

## 출처·라이선스·고정 버전

| 원본 | 확보 범위 | 원본의 라이선스 표기 |
|---|---|---|
| [relbert/analogy_questions](https://huggingface.co/datasets/relbert/analogy_questions) | 모든 원본 문항 JSONL과 README | README 본문 CC-BY-NC-4.0; 상단 메타데이터 `other` |
| [uberspot/OpenTriviaQA](https://github.com/uberspot/OpenTriviaQA) | 원문 카테고리·설명·라이선스·유틸리티 소스 | CC-BY-SA-4.0 |
| [stmueller/pebl](https://github.com/stmueller/pebl) | 14개 과제, 공통 media·pebl-lib, README·COPYING | 상위 GPL-2.0; 개별 자극·폰트·파일의 별도 조건도 보존·확인 |
| [jspsych/jspsych-timelines](https://github.com/jspsych/jspsych-timelines) | 5개 timeline, README·LICENSE·의존성 명세 | MIT |

원본 README, COPYRIGHT/라이선스, 인용 정보와 제공된 자극별 고지를 보존했습니다. 이 패키지의 모든 파일을 하나의 새 라이선스로 재지정하지 않습니다. Analogy의 비상업 조건, OpenTriviaQA의 SA 조건, PEBL 코드의 GPL 조건과 개별 자극 조건은 제품에 포함·수정·배포하기 전에 확인하십시오. 이 표는 원본의 표기를 기록한 것입니다.

고정 다운로드 참조는 `reports/sources.json`, 원격 파일 목록은 `reports/*_tree.json`에 기록했습니다.

## Python으로 원본 읽기

패키지 폴더에서 실행합니다. 아래 읽기 도구는 Python 표준 라이브러리만 사용합니다.

```python
from tools.read_quizzes import read_analogy, read_trivia

q = next(read_analogy('sources/analogy_questions/dataset/bats/test.jsonl'))
print(q['stem'], q['choice'], q['answer'])

q = next(read_trivia('sources/OpenTriviaQA/categories/general'))
print(q['question'], q['answer_text'], q['choices'])
```

`tools/audit.py`로 구조와 원격 blob 비교 결과를 다시 검사할 수 있습니다. 다운로드 후 원격 데이터를 새로 조회하지 않고 보존한 트리와 비교합니다. `tools/download.py`는 보존한 고정 Git 참조를 사용하지만, Analogy 재다운로드는 현재 최신 버전을 새로 조회하므로 새 버전이 기록됩니다. 모든 자료를 기존 고정 버전으로 재현하려면 `reports/sources.json`의 참조를 사용하십시오.
