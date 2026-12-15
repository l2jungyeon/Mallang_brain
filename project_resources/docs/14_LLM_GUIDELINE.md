# 14. LLM 결과 설명(가이드라인) 사용 안내

작성 2026-11-21 이채욱. 대상: 팀 4명. 검사 결과 화면의 "가이드라인"을 Claude가 쓰도록 연결했다. 이 문서는 지금 어떻게 동작하는지, 비용, 끄는 법, 테스트 방법을 정리한다.

## 1. 지금 상태

- 서버(`backend/.env`)가 `GUIDELINE_MODE=bedrock`이다. 검사 결과가 나오면 서버가 **Claude Opus 5**에게 결과 설명을 한 번 요청한다(약 10–20초).
- 경로: 서버 → 수업용 **NxtCloud LLM 게이트웨이**(`https://bedrock.nxtcloud.kr`, AWS Bedrock 중계) → Claude. 서버 AWS 역할에는 Bedrock 권한이 없어서 게이트웨이를 쓴다.
- 모델: `bedrock-claude-opus-5`. 거절·오류가 나면 `bedrock-claude-opus-4-8`로 한 번 더 시도한다. 게이트웨이는 별칭만 받는다(`claude-opus-5-5` 같은 원래 이름은 403).
- 키: 이채욱 키 하나를 `backend/.env`의 `LLM_API_KEY`에 넣어 **팀 서버가 함께 쓴다**.

## 2. 비용 — 꼭 읽어 주세요

- `mserve`·`mweb`은 `backend/.env`를 읽는다. 그래서 **검사를 돌릴 때마다 LLM이 호출되고, 비용은 이채욱 키 한도에서 빠진다**(Opus 5 기준 회당 대략 몇 센트).
- **LLM 설명이 필요 없는 테스트는 앞에 `GUIDELINE_MODE=mock`을 붙인다.** 이렇게 하면 고정 설명이 나오고 호출이 없다.

```bash
GUIDELINE_MODE=mock mserve cdt,speech,tmt_recall
GUIDELINE_MODE=mock mweb http cdt,speech,tmt_recall
```

- 백엔드 자동 테스트는 원래 `GUIDELINE_MODE=mock`으로 돌린다. 테스트는 가짜 제공자를 쓰므로 호출하지 않는다.
- 한도를 다 쓰면 결과 화면에 `LLM_QUOTA_EXHAUSTED`가 뜬다. 검사 결과·영역 판정·활동은 그대로 나오고 설명만 빠진다. 그때는 이채욱에게 알려 준다.

## 3. Claude에게 보내는 것과 보내지 않는 것

> 2026-11-24 갱신(김지웅): 선 잇기·회상 수치와 직접 그린 시계 그림도 보낸다. 모델은 Haiku(빠름) → 실패 시 Sonnet 5.
>
> 2026-11-25 정정(이정연): **모델 출력은 LLM 에 보낸다** — 모델 결과를 쉬운 말로 설명하는 것이 서비스 목적이다. 예전 "확률은 보내지 않는다"는 잘못 적힌 것. 음성은 말하기 패턴 지수(P(MCI·치매) 0–1)와 서버 Whisper 전사문을 보낸다(프롬프트 v6). Q5 점수는 아직 안 보냄(이희상 추가 예정). 원칙은 START.md 'LLM 결과 설명에 무엇을 보내나'.

| 보낸다 (허용 목록, `approved_snapshot`) | 보내지 않는다 |
|---|---|
| 검사별 상태와 출처(model / mock / measured / not_submitted) | 세션·사용자 ID, 파일, 경로, 키 |
| 시계 그리기 정수 점수(0–5)와 만점, **채점된 경우 사용자가 그린 시계 그림(이미지)** → 그림 이야기(`drawing_note`) | 학습 데이터 원본(NHATS·PROCESS-2·ADNI) |
| **음성: 말하기 패턴 지수(0–1, 소수 둘째), 전사문(최대 1500자, `GUIDELINE_SEND_TRANSCRIPT=0` 으로 끔), 말한 동물 이름·개수·반복, 그림 요소 중 말한 것/안 한 것, 녹음 또렷함 3단계** | |
| **선 잇기 걸린 시간·순서 실수·못 이은 동그라미, 회상 바로/나중에 떠올린 개수(10개 중)** | |
| 고정된 한계 문구(예: "연구용 모델의 참고 결과") | |
| 영역 상태·근거·권장 단계(follow_up / practice / none) | |
| Q5 "추가 확인 권고 여부"(예/아니오) | |

생성된 문장은 서버가 검증한 뒤에만 화면에 나온다.
- 데이터에 없는 숫자 금지
- 진단·질병명·"정상" 같은 금지어
- 예시 항목에는 "예시", 미평가 항목에는 "미평가"

검증에 걸리면 설명 대신 오류 코드가 나온다. 프롬프트·검증 코드: `backend/app/guidelines.py`(공용 파일 — 고치려면 `mlock`), 판정 단계: [11_DOMAIN_RULES](../development_plan/11_DOMAIN_RULES.md).

## 4. LLM 테스트 방법

세 가지 중 필요한 것만 한다. 모두 `GUIDELINE_MODE=mock` **없이** 실행해야 LLM이 호출된다.

### 4-1. 연결만 빠르게 확인 (서버 터미널, 1회 호출)

```bash
cd /home/ubuntu/work/<이름>/Mallang_brain
set -a; . backend/.env; set +a
backend/.venv/bin/python -m backend.check_guideline
```

`guideline_check status=succeeded code=none model=bedrock-claude-opus-5`가 나오면 연결된 것이다. 실패하면 `code=`의 오류 코드를 6장 표에서 찾는다.

### 4-2. 웹에서 전체 흐름 (Android 없이)

```bash
mweb http cdt,speech,tmt_recall     # backend/.env 를 읽어 LLM 켜짐
```

브라우저로 `http://localhost:<내 포트+1>`을 연다(VS Code 포트 탭에 자동으로 뜬다). 검사를 진행하고 결과 화면 아래 **가이드라인** 칸을 본다(5장). 녹음이 안 되는 검사는 **이 검사 건너뛰기**를 써도 된다.

### 4-3. 실기기 (Galaxy 등, 무선 디버깅)

[13_DEVICE_APK_TEST](13_DEVICE_APK_TEST.md)와 같고, 3단계 서버 실행만 아래처럼 바꾼다. `.env`를 먼저 읽고 `GUIDELINE_MODE=mock`을 뺀다.

```bash
tmux new -s device            # 이미 있으면: tmux attach -t device → Ctrl+C 로 기존 서버 종료
cd /home/ubuntu/work/<이름>/Mallang_brain
set -a; . backend/.env; set +a
PORT=$((MALLANG_PORT + 10000))
CDT_PRELOAD=1 REAL_ANALYZERS=cdt,speech,tmt_recall \
  backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port $PORT --no-access-log --log-level warning
curl -s http://127.0.0.1:$PORT/api/v1/health    # "guideline_mode":"bedrock" 확인
```

APK는 다시 빌드할 필요가 없다. LLM은 서버에서만 호출된다.

## 5. 결과 화면에서 확인할 것

| 상황 | 가이드라인 칸 표시 | 확인 포인트 |
|---|---|---|
| 생성 중 | "가이드라인을 생성하고 있습니다…" | 검사 결과·영역 판정은 먼저 보인다 |
| 성공 | "Claude(AWS Bedrock) 생성 가이드라인 · 입력은 실제 모델 결과 포함" + 요약·영역별·검사별 문장·다음 할 일 | 영역 문장이 판정과 맞는지(추가 확인 → 전문가 확인 권유, 연습 → 연습 권유, 신호 없음 → 단정 안 함). 시계 점수 외 숫자가 없는지. 건너뛴 검사는 "미평가"인지 |
| 실패 | 오류 코드 + **가이드라인만 재시도** 버튼 | 검사 결과는 그대로 남는지. 재시도는 최초 포함 3번까지 |
| 모든 검사를 건너뜀 | "앱 안내 · LLM 생성 아님" | 서버·LLM을 부르지 않음 |
| `GUIDELINE_MODE=mock` | "고정 데모 가이드라인 · LLM 생성 아님" | 호출 없음 |

해 볼 만한 경우:
1. 5종 모두 수행
2. 한두 검사 건너뛰기("미평가" 표시)
3. 회상을 거의 못 맞히기(일화 기억 "추가 확인 권장" → 전문가 확인 권유 문장)
4. 서버를 `GUIDELINE_MODE=mock`으로 다시 띄워 고정 설명과 비교

어색한 문장·잘못된 내용은 화면 문구만 옮겨 적어 이채욱에게 알려 준다. 개인정보가 담긴 화면은 공유하지 않는다.

## 6. 오류 코드

| 코드 | 뜻 | 할 일 |
|---|---|---|
| `LLM_NOT_CONFIGURED` | 키가 서버에 없음, 또는 `.env`를 안 읽고 서버를 띄움 | `set -a; . backend/.env; set +a` 후 다시 실행 |
| `LLM_PERMISSION_ERROR` | 키에 열리지 않은 모델 | `.env`의 `BEDROCK_MODEL`이 별칭(`bedrock-claude-opus-5`)인지 확인 |
| `LLM_QUOTA_EXHAUSTED` | 키 한도 소진(게이트웨이 422) | 이채욱에게 알림 |
| `LLM_RATE_LIMIT` | 너무 자주 요청 | 잠시 뒤 **가이드라인만 재시도** |
| `LLM_TIMEOUT` / `LLM_CONNECTION_ERROR` / `LLM_PROVIDER_ERROR` | 시간 초과·네트워크·게이트웨이 오류 | 잠시 뒤 재시도, 계속되면 알림 |
| `LLM_FACT_MISMATCH` / `LLM_UNSAFE_OUTPUT` / `LLM_INVALID_OUTPUT` | 생성 문장이 서버 검증에 걸림(사실 불일치·금지어·형식) | 재시도. 반복되면 결과 상황과 함께 알림(검증은 끄지 않는다) |

## 7. 지켜 주세요

- 키(`sk-…`)는 `backend/.env`에만 둔다. 채팅·BOARD·문서·저장소·스크린샷에 남기지 않는다. 노출됐으면 바로 이채욱에게 알린다(재발급).
- 모델을 바꾸려면 `backend/.env`의 `BEDROCK_MODEL`을 고친다(예: 비용을 줄이려면 `bedrock-haiku`). 팀 전체에 영향이 있으니 `mlock claim backend/.env` 후 고치고 `mnote`로 알린다.
- 결과 설명은 선별 참고용이며 진단이 아니다.
