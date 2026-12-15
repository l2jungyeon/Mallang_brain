<div align="center">

# 🧠 말랑뇌 · Mallang Brain

**휴대폰으로 하는 인지기능 선별검사 앱**

검사하고 → 쉬운 말로 결과를 듣고 → 나에게 맞는 두뇌 활동을 해요

</div>

> [!IMPORTANT]
> 말랑뇌는 **선별 참고용**이에요. 치매나 경도인지장애(MCI)를 **진단하지 않아요.**
> 모델은 영어·종이 검사 데이터로 학습했고, 한국어·스마트폰 입력에서는 아직 검증되지 않았어요.

<br>

## 목차

1. [말랑뇌는 이렇게 동작해요](#1-말랑뇌는-이렇게-동작해요)
2. [빠른 시작](#2-빠른-시작)
3. [받아야 할 파일 — 주소 모음](#3-받아야-할-파일--주소-모음)
4. [설정](#4-설정)
5. [분석 모델](#5-분석-모델)
6. [시스템 구조](#6-시스템-구조)
7. [폴더 안내](#7-폴더-안내)
8. [테스트](#8-테스트)
9. [데이터·개인정보 원칙](#9-데이터개인정보-원칙)
10. [문서 · 팀](#10-문서--팀)

<br>

## 1. 말랑뇌는 이렇게 동작해요

```
 ① 검사                    ② 결과                       ③ 활동
 ─────────                ─────────                    ─────────
 단어 외우기               MCI 선별 단계                 7개 인지 영역
 시계 그리기         →     1 정상 · 2 주의 · 3 MCI 위험  →   29가지 활동 · 300개 문제
 그림 보고 말하기           말랑이의 쉬운 설명              난이도 자동 조절
 동물 이름 말하기           검사별 · 영역별 결과
 선 잇기 (TMT-B)
 단어 다시 떠올리기
```

- 검사는 언제든 **건너뛸 수 있어요.** 건너뛴 검사는 0점이 아니라 '미실시'로 표시돼요.
- **말랑이**(LLM)가 모든 결과를 종합해 선별 단계와 이유를 쉬운 말로 알려 줘요.

<br>

## 2. 빠른 시작

> 서버 없이 화면만 보고 싶다면 **4단계**로 바로 가세요. 서버가 없으면 앱이 데모 결과를 보여 줘요.

**1단계 — 코드 받기**

```bash
git clone https://github.com/l2jungyeon/Mallang_brain.git
cd Mallang_brain
```

**2단계 — 모델 가중치 받기**

[3-1 모델 가중치](#3-1-모델-가중치--실제-분석에-필요)의 명령을 그대로 실행하세요. 받은 파일은 `/home/ubuntu/models/` 아래에 놓여요.

**3단계 — 서버 실행**

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt -r requirements-llm.txt \
                      -r requirements-cdt.txt -r requirements-speech.txt
cp .env.example .env        # LLM 설정을 채워요 (4. 설정 참고)
cd ..

REAL_ANALYZERS=cdt,speech,tmt_recall \
  backend/.venv/bin/python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000
```

`http://localhost:8000/api/v1/health` 에서 서버 상태를 확인할 수 있어요.

**4단계 — 앱 실행** (Flutter 3.47.5 / Dart 3.13.4)

```bash
flutter pub get

# 서버 없이 (데모 결과)
flutter run

# 서버와 연결
flutter run --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://<서버 주소>:8000

# Android APK 만들기
flutter build apk --debug --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://<서버 주소>:8000
```

> 💡 iPhone 빌드는 Mac이 필요해요. Mac이 없으면 GitHub Actions(`.github/workflows/ios-unsigned-ipa.yml`)를 쓰세요. → [iPhone 안내](project_resources/development_plan/15_IPHONE.md)

<br>

## 3. 받아야 할 파일 — 주소 모음

| 구분 | 앱 실행에 필요? | 어디서 받나 |
|---|:---:|---|
| [3-1 모델 가중치](#3-1-모델-가중치--실제-분석에-필요) | 실제 분석 시 ✅ | 이 저장소 Release · Hugging Face |
| [3-2 그림 설명 자극](#3-2-그림-설명-자극--선택) | 선택 | 직접 라이선스 구매 |
| [3-3 학습 데이터](#3-3-학습-데이터--재학습할-때만) | ❌ (재학습할 때만) | 각 데이터 기관에 이용 신청 |
| [3-4 저장소에 이미 있는 것](#3-4-저장소에-이미-들어-있는-것) | — | 받을 필요 없음 |

### 3-1. 모델 가중치 — 실제 분석에 필요

가중치는 git에 넣지 않았어요. **이 저장소의 비공개 Release** [`models-2026-12-15`](https://github.com/l2jungyeon/Mallang_brain/releases/tag/models-2026-12-15)에 있어요.

> [!NOTE]
> 비공개 저장소라서 **저장소 권한이 있는 GitHub 계정**으로만 받을 수 있어요.
> 브라우저는 로그인한 상태로 링크를 누르고, 터미널은 `gh auth login` 후 `gh release download`를 쓰세요.

**① 시계 그리기 (CDT) — 약 4.9 GB** → 놓을 곳 `/home/ubuntu/models/cdt/ENS10/`

| 파일 | 크기 | 놓을 곳 (`ENS10/` 아래) |
|---|---:|---|
| [cdt_ENS10_configs.tar.gz](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_configs.tar.gz) | 작음 | 압축 풀기 (`manifest.json`, 각 `config.yaml`, `ensemble.json`) |
| [cdt_ENS10_P_baseline_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_baseline_seed0_best.pt) | 327 MB | `P_baseline/seed0/best.pt` |
| [cdt_ENS10_P_baseline_seed1_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_baseline_seed1_best.pt) | 327 MB | `P_baseline/seed1/best.pt` |
| [cdt_ENS10_P_baseline_seed2_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_baseline_seed2_best.pt) | 327 MB | `P_baseline/seed2/best.pt` |
| [cdt_ENS10_P_ls_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_ls_seed0_best.pt) | 327 MB | `P_ls/seed0/best.pt` |
| [cdt_ENS10_P_plus_r384_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_plus_r384_seed0_best.pt) | 329 MB | `P_plus_r384/seed0/best.pt` |
| [cdt_ENS10_P_r384_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_r384_seed0_best.pt) | 329 MB | `P_r384/seed0/best.pt` |
| [cdt_ENS10_P_r384_seed1_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_r384_seed1_best.pt) | 329 MB | `P_r384/seed1/best.pt` |
| [cdt_ENS10_P_r384_seed2_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_r384_seed2_best.pt) | 329 MB | `P_r384/seed2/best.pt` |
| [cdt_ENS10_P_vitl_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_vitl_seed0_best.pt) | 1.2 GB | `P_vitl/seed0/best.pt` |
| [cdt_ENS10_P_vitl_r384_seed0_best.pt](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/cdt_ENS10_P_vitl_r384_seed0_best.pt) | 1.2 GB | `P_vitl_r384/seed0/best.pt` |

**② 음성 (그림 설명 · 동물 이름) — 약 1.6 GB**

| 파일 | 크기 | 어디서 | 놓을 곳 |
|---|---:|---|---|
| [speech_p2_voice_v1.tar.gz](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/speech_p2_voice_v1.tar.gz) | 4 MB | 이 저장소 Release | `/home/ubuntu/models/speech/` 에 압축 풀기 → `p2_voice/` |
| faster-whisper large-v3-turbo | 1.6 GB | 🤗 [dropbox-dash/faster-whisper-large-v3-turbo](https://huggingface.co/dropbox-dash/faster-whisper-large-v3-turbo) (MIT, 공개) | `/home/ubuntu/models/speech/whisper/large-v3-turbo/` |

**③ 선 잇기 · 단어 회상 (Q5) — 1 MB**

| 파일 | 크기 | 놓을 곳 |
|---|---:|---|
| [tmt_recall_q5_v1.tar.gz](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/tmt_recall_q5_v1.tar.gz) | 1 MB | `/home/ubuntu/models/tmt_recall/` 에 압축 풀기 → `q5_v1/` |

**④ 무결성 확인** — [models.sha256](https://github.com/l2jungyeon/Mallang_brain/releases/download/models-2026-12-15/models.sha256) (모든 가중치의 sha256)

#### 한 번에 받기

```bash
# 0) 준비: GitHub 로그인
gh auth login

# 1) Release 파일 전부 받기
mkdir -p ~/mallang_models && cd ~/mallang_models
gh release download models-2026-12-15 -R l2jungyeon/Mallang_brain

# 2) 제자리에 풀기
M=/home/ubuntu/models
mkdir -p $M/cdt $M/speech $M/tmt_recall
tar -xzf cdt_ENS10_configs.tar.gz -C $M/cdt
for f in cdt_ENS10_*_best.pt; do
  p=${f#cdt_ENS10_}; m=${p%_seed*}; s=${p#${m}_}; s=${s%_best.pt}
  mkdir -p $M/cdt/ENS10/$m/$s && cp "$f" $M/cdt/ENS10/$m/$s/best.pt
done
tar -xzf speech_p2_voice_v1.tar.gz -C $M/speech
tar -xzf tmt_recall_q5_v1.tar.gz   -C $M/tmt_recall

# 3) Whisper 받기 (Hugging Face, 공개)
pip install -U "huggingface_hub[cli]"
huggingface-cli download dropbox-dash/faster-whisper-large-v3-turbo \
  --revision 0a363e9161cbc7ed1431c9597a8ceaf0c4f78fcf \
  --local-dir $M/speech/whisper/large-v3-turbo

# 4) 확인 — 모두 OK 가 나와야 해요
cd $M && awk '{print $1"  "$3}' ~/mallang_models/models.sha256 | grep -v '\.cache' | sha256sum -c
```

#### 모델별 실행 환경 만들기

| 모델 | 할 일 |
|---|---|
| 음성 | `cd $M/speech/p2_voice && python3 -m venv .venv && .venv/bin/pip install -r requirements.txt && .venv/bin/python verify.py` — **verify 통과 필수** |
| Q5 | **Python 3.11.8** 로 `$M/tmt_recall/q5_v1/.venv` 를 만들고 `requirements.txt` 설치 (예: `uv venv --python 3.11.8 .venv && uv pip install --python .venv/bin/python -r requirements.txt`). 확인: `.venv/bin/python -m unittest -v test_q5_adapter` |
| CDT | 서버 가상환경에 `backend/requirements-cdt.txt` (3단계에서 설치됨) |

> 경로를 바꾸고 싶으면 `CDT_MODEL_DIR`, `SPEECH_MODEL_DIR`, `SPEECH_ASR_MODEL_DIR` 환경변수를 쓰세요.
> Q5 경로(`/home/ubuntu/models/tmt_recall/q5_v1`)는 `backend/app/analyzers/tmt_recall.py` 에 고정돼 있어요.

### 3-2. 그림 설명 자극 — 선택

| 파일 | 어디서 | 놓을 곳 |
|---|---|---|
| Cookie Theft 그림 (`cookie_theft.png`) | Boston Diagnostic Aphasia Examination © PRO-ED, Inc. — **직접 라이선스를 구해야 해요** | `/home/ubuntu/models/speech/stimuli/` (최대 5 MB, `SPEECH_STIMULUS_DIR` 로 변경 가능) |

저작권 때문에 저장소와 Release에 넣지 않았어요. **없어도 돼요.** 그림이 없으면 앱이 직접 만든 공원 그림을 써요.

### 3-3. 학습 데이터 — 재학습할 때만

> [!WARNING]
> 앱을 실행하는 데는 **필요 없어요.** 세 데이터 모두 **연구자 등록과 이용 동의(DUA)가 필요**하고 재배포가 금지돼요.
> 받은 데이터를 이 저장소, 다른 공개 저장소, AI 서비스(ChatGPT·Claude 등)에 올리면 안 돼요.

| 데이터 | 쓰는 모델 | 받는 곳 | 받는 방법 |
|---|---|---|---|
| **NHATS** (National Health and Aging Trends Study) | 시계 그리기 | [nhats.org — Data Access](https://www.nhats.org/researcher/data-access) | 사이트 가입(모든 파일 필수) → Sensitive · Restricted 파일은 추가 신청 |
| **PROCESS-2** (자발 발화 기반 인지 저하 예측 챌린지) | 음성 | [PROCESS Challenge](https://processchallenge.github.io/) | 챌린지 참가 등록 → 주최측 DUA 서명 후 배포 |
| **ADNI** (Alzheimer's Disease Neuroimaging Initiative) | Q5 | [ADNI 데이터 안내](https://adni.loni.usc.edu/data-samples/adni-data/) · [LONI IDA](https://ida.loni.usc.edu/) | IDA 가입 → ADNI 데이터 이용 신청 → 승인 후 다운로드 |

> 학습 코드는 이 저장소에 없어요. 각 모델 담당자에게 문의하세요. (CDT: 김지웅 · 음성: 이정연 · Q5: 이희상)

### 3-4. 저장소에 이미 들어 있는 것

| 내용 | 위치 | 출처 · 라이선스 |
|---|---|---|
| 인지 활동 콘텐츠 300개 · 그림 | `cognitive_health_data/bundled/` | 출처별 라이선스는 [cognitive_health_data/README.md](cognitive_health_data/README.md), 그림 고지는 `bundled/NOTICE.md` |
| 글꼴 Pretendard | `assets/fonts/pretendard/` | [orioncactus/pretendard](https://github.com/orioncactus/pretendard) (SIL OFL) |
| 앱 아이콘 · 말랑이 캐릭터 | `assets/`, `tool/app_icon/` | 팀 자체 제작 |

<br>

## 4. 설정

서버 설정은 `backend/.env` 에 적어요. git에는 올라가지 않아요. 예시는 [`backend/.env.example`](backend/.env.example)에 있어요.

| 환경변수 | 하는 일 | 예시 |
|---|---|---|
| `REAL_ANALYZERS` | 실제 모델로 돌릴 검사. 비우면 전부 데모 결과 | `cdt,speech,tmt_recall` |
| `GUIDELINE_MODE` | 말랑이 설명을 만드는 방식 | `bedrock` · `openai` · `mock` |
| `APP_ACCESS_TOKEN` | 공개 서버에서 앱 요청만 받기 | 임의의 긴 문자열 |
| `CDT_PRELOAD` · `SPEECH_ASR_PRELOAD` | 서버를 켤 때 모델 미리 올리기 (첫 시계 분석 약 53초 → 바로) | `1` |
| `CDT_MODEL_DIR` · `SPEECH_MODEL_DIR` · `SPEECH_ASR_MODEL_DIR` | 가중치 위치 바꾸기 | 3-1 경로가 기본값 |

> ⚠️ 세 모델을 모두 켜면 메모리를 **약 5 GB** 써요.

자세한 내용은 [backend/README.md](backend/README.md)와 [API 계약](project_resources/docs/03_API_CONTRACT.md)을 보세요.

<br>

## 5. 분석 모델

| 검사 | 모델 | 학습 데이터 | 앱에 보이는 값 | 성능 (학습 데이터 기준) |
|---|---|---|---|---|
| 🕐 시계 그리기 | ViT + CORAL 10개 앙상블 | NHATS | 0–5점 | 정확도 0.735 · κ 0.869 (종이 스캔) |
| 🗣️ 그림 설명 · 동물 이름 | 말하기·쉬기 파형 특징 + Random Forest, Whisper 전사 | PROCESS-2 (영어) | MCI 가능성 0–1 | 언어와 무관한 특징만 사용 |
| 🔗 선 잇기 · 단어 회상 | Q5 (LR · RF 앙상블, 입력 5개) | ADNI | Q5 점수 | AUC 0.850 (ADNI-3) |
| 💬 결과 설명 | Claude (LLM-as-a-judge) | — | 선별 단계 1·2·3 + 이유 | 검증 전 |

- 모든 결과에는 학습 데이터와 앱 입력의 차이가 `quality_flags`로 함께 기록돼요. 언어, 종이 대신 손가락, 측정 절차가 달라요.
- 말랑이의 글은 서버가 다시 검사해요. "진단·치매·정상·위험" 같은 말과 근거 없는 숫자는 쓸 수 없어요.

<br>

## 6. 시스템 구조

```mermaid
flowchart LR
  App["📱 Flutter 앱<br/>Android · iOS · Web"] -->|HTTPS| API["FastAPI 서버"]
  API --> CDT["🕐 시계 모델"]
  API --> SP["🗣️ 음성 모델"]
  API --> Q5["🔗 Q5 모델"]
  CDT --> G["설명에 쓸 값 추리기"]
  SP --> G
  Q5 --> G
  G --> LLM["💬 Claude"]
  LLM --> V["✅ 출력 검사"]
  V --> App
```

| 원칙 | 내용 |
|---|---|
| 앱 | 화면, 검사 입력, 결과 표시, 활동만 맡아요. **모델·LLM·키는 서버에만** 있어요 |
| 데모 결과 | 실제 모델이 꺼진 검사는 `데모 결과 · 실제 분석 아님`으로 표시해요 |
| LLM에 보내는 것 | 모델 결과, 시계 그림, 말한 내용(글), 회상 점수 |
| LLM에 보내지 않는 것 | 녹음 파일, 이름·ID, 파일 경로, 학습 데이터 |

<br>

## 7. 폴더 안내

```text
Mallang_brain/
├── lib/                        Flutter 앱
│   ├── app/                    화면 흐름 · 디자인 · 문구 · 설정
│   └── features/
│       ├── screening/          검사 입력 · 결과 화면
│       └── programs/           인지 활동 · 난이도 조절
├── backend/                    FastAPI 서버
│   ├── app/
│   │   ├── main.py             API
│   │   ├── analyzers/          시계 · 음성 · Q5 분석기
│   │   └── guidelines.py       말랑이 설명 (프롬프트 · 출력 검사)
│   ├── tests/
│   └── openapi.json            API 명세
├── test/                       Flutter 테스트
├── cognitive_health_data/      활동 콘텐츠 · 출처
├── assets/                     글꼴 · 아이콘
├── tool/                       아이콘 · HTTPS · iOS · 웹 배포 스크립트
└── project_resources/          요구사항 · 설계 · 계획 문서
```

<br>

## 8. 테스트

```bash
# 앱
dart format lib test && flutter analyze && flutter test

# 서버 (LLM 호출 없이)
GUIDELINE_MODE=mock backend/.venv/bin/python -m pytest backend/tests -q

# 시계 모델 — 합성 그림으로 확인
backend/.venv/bin/python backend/scripts/cdt_smoke.py
```

최근 기록은 Flutter 292개 통과(2026-12-03), 서버 213개 통과(2026-11-28)예요. 테스트는 **합성 데이터로만** 해요.

<br>

## 9. 데이터·개인정보 원칙

- 🔒 이 저장소와 모델 Release는 **비공개로 유지**해요. 가중치가 이용 제한이 있는 데이터로 학습됐어요.
- 🚫 학습 데이터 원본(NHATS · PROCESS-2 · ADNI)은 저장소에 **없고, 넣으면 안 돼요.**
- 🎙️ 사용자의 녹음, 그림, 말한 내용은 검사 중 메모리와 임시 파일에만 두고, 로그와 저장소에 남기지 않아요.
- 🔑 API 키는 `backend/.env` 에만 둬요.

<br>

## 10. 문서 · 팀

| 알고 싶은 것 | 문서 |
|---|---|
| 지금까지 무엇을 했나 | [Progress.md](Progress.md) |
| 무엇을 만드나 · 어떻게 생겼나 | [요구사항](project_resources/docs/01_REQUIREMENTS.md) · [아키텍처](project_resources/docs/02_ARCHITECTURE.md) · [UI 가이드](project_resources/docs/08_UI_DESIGN_GUIDE.md) |
| 앱과 서버는 어떻게 대화하나 | [API 계약](project_resources/docs/03_API_CONTRACT.md) · [OpenAPI](backend/openapi.json) |
| 말랑이 설명 · 선별 단계 기준 | [LLM 가이드라인](project_resources/docs/14_LLM_GUIDELINE.md) · [영역 규칙](project_resources/development_plan/11_DOMAIN_RULES.md) |
| 배포 · 휴대폰 테스트 | [HTTPS 서버](project_resources/development_plan/12_HTTPS_SERVER.md) · [APK 테스트](project_resources/docs/13_DEVICE_APK_TEST.md) |
| 테스트 계획 | [테스트 계획](project_resources/docs/09_TEST_PLAN.md) · [E2E](project_resources/docs/11_E2E_TEST_PLAN.md) · [로드맵](project_resources/docs/04_ROADMAP.md) |
| 개발 규칙 | [AGENTS.md](AGENTS.md) · [서버 가이드](말랑뇌서버가이드.md) |

| 팀원 | 맡은 일 |
|---|---|
| 이채욱 | Flutter 앱 · 디자인 · 서버 핵심 · 배포 |
| 김지웅 | 시계 그리기 모델 |
| 이정연 | 음성 모델 · 말랑이 설명 · 서버 관리 |
| 이희상 | 선 잇기 · 단어 회상 모델 |

<div align="center"><sub>캡스톤 디자인 프로젝트 · 2026</sub></div>
