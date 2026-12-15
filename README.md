# 말랑뇌 만들기 · Mallang Brain

> 스마트폰으로 하는 **인지기능 선별검사 → 쉬운 말로 풀어 쓴 결과 → 맞춤 인지 건강 활동**을 하나로 잇는 한국어 앱

말랑뇌는 시계 그리기, 그림 설명, 동물 이름 말하기, 선 잇기, 단어 기억 검사를 휴대폰에서 진행합니다. 서버의 AI 모델이 결과를 분석하고, LLM 캐릭터 **말랑이**가 그 결과를 쉬운 말로 설명합니다. 결과에 따라 7개 인지 영역의 활동 프로그램을 추천합니다.

> [!IMPORTANT]
> 말랑뇌는 **선별 참고용**이며 치매·경도인지장애(MCI)를 **진단하지 않습니다**. 모델은 영어·종이 검사 데이터로 학습했고, 한국어·스마트폰 입력에서의 임상 타당성은 검증되지 않았습니다.

---

## 한눈에 보기

| 단계 | 사용자가 하는 일 | 서버가 하는 일 |
|---|---|---|
| 1. 검사 | 단어 학습·즉시 회상 → 시계 그리기 → 그림 설명 → 동물 이름 말하기 → 선 잇기(TMT-B) → 지연 회상 | 검사마다 분석 모델 실행 (건너뛴 검사는 '미실시', 0점 처리 안 함) |
| 2. 결과 | **MCI 선별 단계**(1 정상 · 2 주의 · 3 MCI 위험)와 이유, 검사별·영역별 결과 확인 | 모델 출력과 입력을 종합해 LLM이 단계와 설명을 작성하고, 서버가 금지어·숫자를 검증 |
| 3. 활동 | 결과에 맞춘 인지 건강 프로그램 (7영역 · 29유형 · 300개 콘텐츠, 난이도 자동 조절) | 활동이 끝나면 말랑이가 두 문장으로 요약 |

## 분석 모델

| 검사 | 모델 | 학습 데이터 | 앱에 보이는 값 | 담당 |
|---|---|---|---|---|
| 시계 그리기 (CDT) | ViT + CORAL 10개 앙상블 (ENS10) | NHATS | 0–5점 (종이 스캔 test 정확도 0.735, quadratic κ 0.869) | 김지웅 |
| 그림 설명 · 의미 유창성 | 파형 기반 말하기·쉬기 구조 특징 + Random Forest (언어 무관) + Faster-Whisper 전사 | PROCESS-2 | MCI 가능성 0–1 (0.5 이상이면 언어·의미 기억 연습 권장) | 이정연 |
| TMT-B · 지연 회상 | Q5 (LR/RF 50:50, 입력 5개) | ADNI (ADNI-3 평가) | Q5 점수 (정상 vs 인지장애 AUC 0.850) | 이희상 |
| 결과 설명 · MCI 선별 단계 | LLM-as-a-judge (Claude, AWS Bedrock 또는 게이트웨이) | — | 1·2·3 단계 + 이유 한 문장, 검사별 설명 | 이정연 |

각 모델은 학습 데이터와 앱 입력의 차이(언어, 종이 대신 손가락, 측정 절차)를 결과의 `quality_flags`에 남깁니다.

## 구조

```mermaid
flowchart LR
  A[Flutter 앱<br/>Android · iOS · Web] -- HTTPS + 앱 토큰 --> B[FastAPI<br/>backend/app/main.py]
  B --> C1[cdt.py<br/>ENS10]
  B --> C2[speech.py<br/>파형 RF + Whisper]
  B --> C3[tmt_recall.py<br/>Q5]
  C1 & C2 & C3 --> D[guidelines.py<br/>허용 값만 추림]
  D --> E[LLM<br/>Bedrock / 게이트웨이]
  E --> F[출력 검증<br/>금지어 · 숫자 · 길이]
  F --> A
```

- 앱은 화면, 검사 입력, 결과 표시, 활동만 맡습니다. **모델 추론·LLM 호출·키는 서버에만** 있습니다.
- `REAL_ANALYZERS`에 적은 분석기만 실제 모델을 돌리고, 나머지는 Mock 결과를 냅니다. Mock 결과는 화면에 `데모 결과 · 실제 분석 아님`으로 표시합니다.
- LLM에 보내는 것은 모델 출력, 시계 그림, 음성 전사문, 회상 수치입니다. 세션 ID, 파일 경로, 녹음 파일, 학습 데이터 원본은 보내지 않습니다.

## 기술 스택

- **앱**: Flutter 3.47.5 / Dart 3.13.4, ChangeNotifier + Navigator, Dio, `record`(PCM16 WAV 16 kHz mono), Pretendard 글꼴
- **서버**: Python FastAPI + uvicorn, PyTorch(CDT), scikit-learn(음성·Q5), faster-whisper, Caddy(HTTPS), systemd
- **LLM**: Anthropic Claude (AWS Bedrock 또는 게이트웨이), 프롬프트 `result_guideline_ko_v11`

## 저장소 구성

```text
lib/
  app/                    앱 공통: 화면 흐름(app.dart) · 디자인(design.dart) · 문구(copy.dart) · 설정
  core/
  features/
    screening/            검사 입력 · 수집 · 결과 화면 (domain / data / presentation)
    programs/             인지 건강 활동 · 회차 계획 · 난이도 조절
backend/
  app/                    FastAPI · 업로드 검증 · LLM 가이드라인 · 영역 규칙
    analyzers/            cdt · speech · speech_asr · tmt_recall
  tests/                  백엔드 테스트
  openapi.json            API 계약 스냅샷
test/                     Flutter 테스트
assets/                   글꼴 · 아이콘 · Mock 결과
cognitive_health_data/    활동 콘텐츠 번들 · 출처·라이선스 · 웹 검토 도구
tool/                     아이콘 렌더링 · HTTPS · iOS 빌드 · 웹 배포 스크립트
project_resources/        요구사항 · 설계 · API 계약 · 테스트 계획 · 개발 계획
```

## 시작하기

### 1. 모델 가중치 받기

가중치는 git에 넣지 않고 이 저장소의 비공개 Release [`models-2026-12-15`](../../releases/tag/models-2026-12-15)에 있습니다. 복원 명령과 sha256 목록은 Release 설명에 있습니다.

| 서버 위치 | 내용 |
|---|---|
| `/home/ubuntu/models/cdt/ENS10/` | CDT 가중치 10개 + 설정 |
| `/home/ubuntu/models/speech/p2_voice/` | 음성 모델 + 합성 음성 검증(`verify.py`) |
| `/home/ubuntu/models/speech/whisper/large-v3-turbo/` | faster-whisper large-v3-turbo (공개 모델, Hugging Face에서 받음) |
| `/home/ubuntu/models/tmt_recall/q5_v1/` | Q5 모델 + 어댑터 (전용 Python 3.11 가상환경) |

### 2. 서버 실행

```bash
cd backend
python -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt -r requirements-llm.txt \
            -r requirements-cdt.txt -r requirements-speech.txt -r requirements-tmt_recall.txt
cp .env.example .env            # GUIDELINE_MODE, LLM 키 등을 채움 (git 제외)
cd .. && REAL_ANALYZERS=cdt,speech,tmt_recall \
  backend/.venv/bin/python -m uvicorn backend.app.main:app --port 8000
```

| 환경변수 | 뜻 |
|---|---|
| `REAL_ANALYZERS` | 실제로 돌릴 분석기 (`cdt,speech,tmt_recall`). 비우면 전부 Mock |
| `GUIDELINE_MODE` | `bedrock` · `openai` · `mock` (결과 설명 생성 방식) |
| `APP_ACCESS_TOKEN` | 공개 서버에서 앱만 받도록 하는 토큰 |
| `CDT_PRELOAD`, `SPEECH_ASR_PRELOAD` | 서버를 켤 때 모델을 미리 로딩 (첫 CDT 분석 약 53초 → 즉시) |
| `CDT_MODEL_DIR`, `SPEECH_MODEL_DIR`, `SPEECH_ASR_MODEL_DIR` | 가중치 위치 변경 |

자세한 내용은 [backend/README.md](backend/README.md)와 [API 계약](project_resources/docs/03_API_CONTRACT.md)을 참고하세요. 세 모델을 모두 올리면 메모리를 약 5GB 씁니다.

### 3. 앱 실행

```bash
flutter pub get
# 서버 없이 화면만 (Mock)
flutter run
# 서버와 연결
flutter run --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://<서버>:8000
# Android APK
flutter build apk --debug --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://<서버>:8000
```

iOS 빌드는 Mac 또는 GitHub Actions(`.github/workflows/ios-unsigned-ipa.yml`)를 씁니다. 안내는 [15_IPHONE.md](project_resources/development_plan/15_IPHONE.md)에 있습니다.

## 테스트

```bash
dart format lib test && flutter analyze && flutter test
GUIDELINE_MODE=mock backend/.venv/bin/python -m pytest backend/tests -q
backend/.venv/bin/python backend/scripts/cdt_smoke.py      # 합성 시계로 CDT 확인
```

최근 기록: Flutter 292개 통과(12-03), 백엔드 213개 통과(11-28). 검증은 합성 데이터로만 합니다.

## 데이터 · 개인정보 원칙

- **학습 데이터 원본(NHATS · PROCESS-2 · ADNI)은 이 저장소에 없습니다.** 이용조건상 재배포, 공개 업로드, AI 서비스 입력이 금지됩니다.
- 이 저장소와 모델 Release는 **비공개 전용**입니다. 가중치도 위 데이터로 학습했으므로 공개하지 않습니다.
- 사용자의 녹음, 그림, 전사문은 세션 메모리와 임시 파일에만 두고 로그나 저장소에 남기지 않습니다.
- API 키는 `backend/.env`와 `/etc/mallang/api.env`에만 둡니다 (git 제외).
- 그림 설명 자극 Cookie Theft(© PRO-ED)는 저장소와 Release에 넣지 않았습니다. 없으면 앱이 자체 공원 그림을 씁니다. 활동 그림의 출처·라이선스는 [cognitive_health_data](cognitive_health_data/README.md)를 보세요.

## 문서

| 문서 | 내용 |
|---|---|
| [Progress.md](Progress.md) | 주차별 개발 진행과 검증 기록 |
| [요구사항](project_resources/docs/01_REQUIREMENTS.md) · [아키텍처](project_resources/docs/02_ARCHITECTURE.md) · [UI 가이드](project_resources/docs/08_UI_DESIGN_GUIDE.md) | 사용자 목표 · 설계 · 접근성 |
| [API 계약](project_resources/docs/03_API_CONTRACT.md) · [OpenAPI](backend/openapi.json) | 앱 ↔ 서버 경계 |
| [LLM 가이드라인](project_resources/docs/14_LLM_GUIDELINE.md) · [영역 규칙](project_resources/development_plan/11_DOMAIN_RULES.md) | 결과 설명 · MCI 선별 단계 · 활동 추천 기준 |
| [HTTPS 서버](project_resources/development_plan/12_HTTPS_SERVER.md) · [실기기 APK 테스트](project_resources/docs/13_DEVICE_APK_TEST.md) | 배포와 휴대폰 확인 |
| [테스트 계획](project_resources/docs/09_TEST_PLAN.md) · [E2E](project_resources/docs/11_E2E_TEST_PLAN.md) · [로드맵](project_resources/docs/04_ROADMAP.md) | 검증 절차와 완료 기준 |
| [AGENTS.md](AGENTS.md) · [서버 가이드](말랑뇌서버가이드.md) | 개발 규칙 · 공용 서버 작업 방식 |

공용 서버 도구(mlock · mserve · mweb 등)와 Caddy · systemd 설정은 별도 비공개 저장소 `Mallang_server`에 백업했습니다.

## 팀

| 이름 | 담당 |
|---|---|
| 이채욱 | Flutter 앱 · 디자인 · 백엔드 핵심 · 배포 |
| 김지웅 | 시계 그리기(CDT) 모델 |
| 이정연 | 음성 모델 · LLM 결과 설명 · 서버 관리 |
| 이희상 | TMT-B · 지연 회상(Q5) 모델 |

캡스톤 디자인 프로젝트 · 2026
