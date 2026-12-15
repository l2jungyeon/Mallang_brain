# 11. 영역 판정 규칙과 맞춤 활동 추천 — screening_rules_v1

기준일 2026-11-21. 작성 이채욱. 구현은 [backend/app/domain_rules.py](../../backend/app/domain_rules.py), 앱 표시는 [copy.dart](../../lib/app/copy.dart)의 `domainStatusText`, 활동 순서는 `ScreeningResult.ruleFocusDomains`.

**성격:** 공개 문헌의 보편 기준을 앱 검사에 그대로 옮긴 **개발용 기준**이다. 선별 참고용이며 진단 기준이 아니다. 각 모델 담당자가 더 맞는 기준(앱 입력으로 검증한 기준)을 주면 이 표를 바꾸고 `RULE_VERSION`을 올린다.

## 1. 판정 단계

| 단계 (`level`) | 앱 표시 | 뜻 |
|---|---|---|
| `follow_up_suggested` | 추가 확인 권장 · 이 영역 활동을 먼저 해요 | 문헌의 손상 기준(평균 −1.5 SD 등)에 해당 |
| `practice_suggested` | 연습 권장 · 이 영역 활동을 먼저 해요 | 더 넓은 기준 또는 모델 양성 판정에 해당 |
| `no_signal` | 이번 검사 기준에서 따로 권할 신호 없음 | 기준에 해당하지 않음. "정상"이라고 하지 않는다 |
| `reference_only` | 모델 참고 결과 · 활동 추천에는 반영 안 함 | 모델 결과는 있으나 판정 기준을 쓰지 않는 검사(음성) |

여러 근거가 한 영역을 가리키면 가장 강한 단계를 쓴다(추가 확인 > 연습 > 신호 없음). Mock 행(실제 분석 아님)은 판정하지 않고 기존 데모 표시를 유지한다.

## 2. 검사별 기준과 근거

| 검사 → 영역 | 추가 확인 권장 | 연습 권장 | 근거 |
|---|---|---|---|
| 시계 그리기 (CDT 모델 예측 점수 0–5) → 시공간·집행기능 | 0–1점 | 2–3점 | NHATS 치매 분류는 시계 그리기 0–1점을 집행기능 손상으로 본다(표본 평균 −1.5 SD, Kasper 등 2013 기술보고서 #5; Sato 등 2022 *Front Neurol* 인용). NHATS 시계 코딩의 이분 판정은 0–3점 손상, 4–5점 비손상(PMC11527222). 0–5 점수 뜻: 0 시계로 알아볼 수 없음 … 3 약간 왜곡, 4 대체로 정확, 5 정확 |
| 즉시+지연 10단어 회상 (합계 0–20) → 일화 기억 | 3점 이하 | — | NHATS 치매 분류의 기억 손상 기준 ≤3(평균 −1.5 SD, 같은 출처). 앱도 10단어 즉시·지연 회상이라 형식이 같다 |
| TMT-B → 집행기능·처리속도 | 300초 안에 마치지 못함 | — | ADNI-2 프로토콜: "Part B 300초 최대, 최대 시간에 도달하면 검사를 중단". 앱 제한 시간과 서버 계약(`TMT_TIME_LIMIT_MS`)도 300초 |
| Q5 (TMT-B·회상 묶음 모델) → 일화 기억·집행기능·처리속도 | — | 모델이 추가 확인을 권함 | 이희상 Q5 모델(ADNI 학습, 정상 vs 인지장애 AUC 0.850)의 자체 판정 |
| 그림 설명·의미 유창성 (음성 모델) → 언어·의미 기억 | 판정하지 않음 | | 모델 담당 flag `threshold_not_calibrated_for_korean`: 한국어 기준값 미보정, 0.5 기준선을 쓰지 말 것 |

**쓰지 않은 기준과 이유**
- TMT-B 완료 시간의 연령·교육 규준(Tombaugh 2004 등)은 나이·학력을 받지 않아 적용하지 않았다.
- 회상의 "연습 권장" 단계에 쓸 공개 기준은 찾지 못해 두지 않았다(Q5 양성만 연습 권장).
- 지남력(NHATS 세 번째 영역)은 앱 검사에 없다.

## 3. 한계 (결과 화면과 LLM 입력에 함께 나감)

- CDT는 모델 예측 점수다(인간 코더 대비 κ 0.869). 종이 스캔으로 학습했고 손가락 그림 성능은 검증 전이다.
- 단어 목록(10개)·TMT 배열(1–13·가–타)은 데모용이다. 원 연구(영어, 종이)와 다르다.
- NHATS 기준은 미국 65세 이상 표본의 −1.5 SD다. 한국 고령자 규준이 아니다.
- 어떤 단계도 진단이 아니며, "신호 없음"을 정상으로 해석하지 않는다.

## 4. 맞춤 활동 추천

근거: ACTIVE 무작위 대조시험(Ball 등 2002 *JAMA*)과 NCBI 체계적 고찰(NBK442446)은 인지훈련이 **훈련한 영역**의 기능을 높이지만 다른 영역으로의 전이는 드물다고 정리한다. 그래서:

1. **추가 확인 권장 영역 → 연습 권장 영역** 순으로 그 영역 활동을 회차 앞쪽에 둔다.
2. 나머지 영역 활동도 계속 포함한다(전이가 드물어서 한 영역만 하지 않는다). 오답률 기반 난이도 조정은 그대로.
3. 서버는 같은 순서로 `recommendations`를 만든다(활동 목록 `programs.json`의 영역 일치). 판정이 바뀐 영역을 근거로 한 데모 추천은 지운다.
4. `no_signal`·`reference_only` 영역은 순서에 영향을 주지 않는다.

## 5. LLM 입력 (Bedrock Claude, `result_guideline_ko_v3`)

영역마다 `basis`(`model`/`measured`/`mock`)와 `signal`(`follow_up`/`practice`/`none`)만 보낸다. 측정 수치(시간·맞힌 개수)·확률은 보내지 않는다. 앱이 잰 TMT-B·회상은 검사 항목에 `source: measured`로 표시한다. 프롬프트: follow_up은 전문가 확인을 부드럽게 권하고 관련 활동 먼저, practice는 꾸준한 연습, none은 신호 없음이되 문제없다고 단정하지 않는다.

## 6. 검증

- 백엔드 [test_domain_reference.py](../../backend/tests/test_domain_reference.py): 경계값(CDT 0–5 각 점수, 회상 3/4점, TMT-B 299 999/300 000 ms), 근거 결합, Mock 미판정, 음성 참고, 추천 순서, 재적용 결과 동일, LLM 입력에 수치 없음, API 흐름.
- Flutter [domain_reference_test.dart](../../test/domain_reference_test.dart): 단계 표시, 수치만 근거인 영역 유지, follow-up → practice → 나머지 활동 순서.

## 출처

- Kasper JD, Freedman VA, Spillman BC. *Classification of Persons by Dementia Status in the National Health and Aging Trends Study.* Technical Paper #5, Johns Hopkins, 2013 — 기준값은 아래 논문의 인용으로 확인(원문 PDF는 접근 실패).
- Sato K 등. Automated Evaluation of Conventional Clock-Drawing Test Using Deep Neural Network. *Front Neurol* 2022;13:896403. https://www.frontiersin.org/journals/neurology/articles/10.3389/fneur.2022.896403/full
- Using Deep Learning Neural Networks to Improve Dementia Detection: Automating Coding of the Clock-Drawing Test. https://pmc.ncbi.nlm.nih.gov/articles/PMC11527222/
- ADNI-2 Protocol §6.1.11 Trail Making Test. https://adni.loni.usc.edu/wp-content/themes/freshnews-dev-v2/documents/clinical/ADNI-2_Protocol.pdf
- ACTIVE (NCT00298558) https://clinicaltrials.gov/study/NCT00298558 · Johns Hopkins 요약 https://publichealth.jhu.edu/2002/active
- AHRQ/NCBI 체계적 고찰, Cognitive Training 결과. https://www.ncbi.nlm.nih.gov/sites/books/NBK442446/
