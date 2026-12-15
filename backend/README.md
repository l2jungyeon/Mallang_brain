# FastAPI 개발 서버 · 검사 분석과 가이드라인

LLM 가이드라인은 **AWS Bedrock의 Claude만** 사용한다(2026-11-21, OpenAI 경로 삭제). 기본 `GUIDELINE_MODE=mock`은 고정 설명이며 외부 호출이 없다.

HTTP로 입력을 검증한다. 기본은 Mock이고 `REAL_ANALYZERS` 설정에 따라 CDT·음성 분석을 실행한다. Q5는 값에 `tmt_recall`을 명시해야 활성화되며 `all` 단독으로는 켜지지 않는다. TMT-B와 즉시·지연 회상 수치는 `metadata.q5_input`으로 보내며, 통합 결과는 `q5_result`로 제공한다. 사용자 활동은 Flutter에서 진행한다. [EC2 실행과 포트 포워딩](../project_resources/docs/11_E2E_TEST_PLAN.md#8-aws-ec2-개발-서버-검증)

## 영역 판정 규칙 — screening_rules_v1 (2026-11-21)

`backend/app/domain_rules.py`가 실제 입력(모델 결과, 앱이 잰 TMT-B·회상 수치)으로 영역 수준을 정한다: 시계 그리기 모델 점수 0–1 추가 확인 권장·2–3 연습 권장(NHATS), 즉시+지연 회상 합계 ≤3 추가 확인 권장(NHATS), TMT-B 300초 미완료 추가 확인 권장(ADNI), Q5 양성 연습 권장. 음성 모델은 판정하지 않고 `reference_only`. Mock 행은 판정하지 않는다. 근거·한계: [11_DOMAIN_RULES.md](../project_resources/development_plan/11_DOMAIN_RULES.md).

## AWS Bedrock(Claude) 가이드라인

팀원용 사용 안내(비용·끄는 법·테스트·오류 코드): [14_LLM_GUIDELINE](../project_resources/docs/14_LLM_GUIDELINE.md).

`GUIDELINE_MODE=bedrock` 이면 `backend/app/guideline_bedrock.py` 가 Anthropic SDK(`anthropic[bedrock]`, `AsyncAnthropicBedrockMantle`)로 Amazon Bedrock 의 Claude 를 부른다. 기본 모델 `anthropic.claude-opus-5-5`, 거절·권한 오류·모델 없음이면 `BEDROCK_FALLBACK_MODEL`(기본 `anthropic.claude-opus-4-8`)로 한 번 더 시도한다. Structured Outputs(JSON schema)와 `effort=low`를 쓴다.

- 패키지: `backend/requirements-llm.txt` (`anthropic[bedrock]`).
- 자격 증명은 코드·저장소에 두지 않는다. SDK 가 서버의 AWS 자격 증명 체인(EC2 역할 등) 또는 `AWS_BEARER_TOKEN_BEDROCK`(Bedrock API 키)을 찾는다.
- 서버 실행 설정은 `backend/.env`(git 제외)에 둔다. `mserve`·`mweb` 이 이 파일을 읽는다. uvicorn 을 직접 띄울 때는 `set -a; . backend/.env; set +a` 후 실행한다.
- LLM 입력은 `approved_snapshot()` 의 허용 목록뿐이다: 검사별 상태와 출처(`model`/`mock`/`measured`/`not_submitted`), 정수 척도 점수(`POINT_SCALES`, 현재 CDT 0–5), 고정 한계 문구(`FLAG_NOTES`), 영역 상태·근거(`model`/`measured`/`mock`)·권장 단계(`follow_up`/`practice`/`none`), Q5 추가 확인 권고 여부, 앱이 잰 선 잇기(걸린 시간·순서 실수·못 이은 동그라미)·회상(바로/나중에 떠올린 개수) 값(`measures`, 2026-11-24). 실제로 채점된 CDT가 있으면 사용자가 그린 시계 그림(640×640 PNG)을 이미지로 함께 보내 `drawing_note`(그림 이야기)를 받는다(판정 보류·예시는 보내지 않음, 끄려면 `GUIDELINE_SEND_DRAWING=0`). 음성·전사문·회상 단어·확률·ID는 보내지 않는다. 프롬프트 `result_guideline_ko_v4`.
- 출력 검증: 데이터에 없는 숫자 금지(그림 설명은 시계 숫자 1~12 추가 허용, 쓸 수 있는 숫자는 요청에 함께 적어 보냄), 예시(mock) 항목엔 예시, 하지 않은 검사·미평가 영역엔 미평가, 진단·질병명 등 금지어("진단이 아니에요" 같은 부정 표현은 허용). 걸린 이유는 `guideline_check_failed field=… banned=… numbers=…`로만 기록(문장 내용은 기록하지 않음).
- 모델(게이트웨이, 2026-11-24): 기본 `bedrock-haiku`(약 5초, 그림 포함 약 10~13초) → 형식·검증 실패·연결/5xx 오류면 `bedrock-claude-sonnet-5`. 일부 게이트웨이 모델이 JSON을 ```json 블록으로 감싸 보내는 것도 받는다.
- 한 job당 자동 생성 한 번, 수동 재시도는 Idempotency-Key로 중복을 막고 최초 포함 최대 3회.
- 확인: `set -a; . backend/.env; set +a; backend/.venv/bin/python -m backend.check_guideline` (합성 미평가 상태로 한 번 호출, 자격 증명 값은 출력하지 않음).
- **수업용 게이트웨이 (2026-11-21 기본 설정)**: `LLM_GATEWAY_URL=https://bedrock.nxtcloud.kr`이 있으면 AWS 자격 증명 대신 NxtCloud LLM 게이트웨이(Bedrock 중계, Anthropic 호환)로 같은 요청을 보낸다. 키는 `LLM_API_KEY`(sk-…, `backend/.env`에만). 모델은 게이트웨이 별칭 `bedrock-claude-opus-5` → 거절(400/403)·거부 시 `bedrock-claude-opus-4-8`. 키로 열린 Claude 별칭(11-21 확인): opus-5, opus-4-8, sonnet-5, haiku(5.5). `claude-…` 원래 이름은 403. 422(한도 소진)는 `LLM_QUOTA_EXHAUSTED`. 키가 없으면 `LLM_NOT_CONFIGURED`이고 요청을 보내지 않는다.
- 11-21 확인: 게이트웨이로 `bedrock-claude-opus-5` 생성·검증 통과(약 13초). 결과 한 번에 Opus 5 기준 대략 몇 센트가 키 주인 한도에서 빠진다. `mserve`·`mweb`도 `backend/.env`를 읽으므로 LLM이 필요 없을 때는 `GUIDELINE_MODE=mock`을 앞에 붙여 실행한다.
- **AWS 직접 연결은 안 됨**: 서버 역할 `SafeRole-inha-capstone-18`이 Bedrock(Mantle·InvokeModel·모델 목록) 전부 `403 AccessDenied`. 해결은 둘 중 하나 — (1) 관리자가 이 역할에 Bedrock 호출 권한(`bedrock:InvokeModel` 등, Mantle 엔드포인트 권한 포함)을 붙이거나, (2) Bedrock 콘솔에서 API 키를 발급해 `backend/.env`에 `AWS_BEARER_TOKEN_BEDROCK=…`로 넣는다(git 제외 파일, 채팅·문서에 값 금지).

| 오류 코드 | 의미·조치 |
|---|---|
| LLM_NOT_CONFIGURED | 모델 설정 또는 자격 증명 없음 |
| LLM_PERMISSION_ERROR / LLM_AUTH_ERROR | IAM 권한 또는 Bedrock API 키 확인 |
| LLM_MODEL_UNAVAILABLE | 해당 리전·계정에서 모델 미제공 |
| LLM_RATE_LIMIT / LLM_TIMEOUT / LLM_CONNECTION_ERROR / LLM_PROVIDER_ERROR | 일시 제한·시간 초과·네트워크·제공자 오류 |
| LLM_INCOMPLETE / LLM_REFUSED | 답변 미완성·생성 거절 |
| LLM_INVALID_OUTPUT / LLM_FACT_MISMATCH / LLM_UNSAFE_OUTPUT | 생성된 설명이 형식·검사 상태·표현 검증에서 거부됨. 검증을 끄지 않고 원인을 고친다 |

## 실행 · 프로젝트 루트 PowerShell

변경된 Python 코드는 Flutter Hot Reload로 반영되지 않는다. 기존 서버를 Ctrl+C로 종료하고 환경변수가 설정된 같은 터미널에서 재시작한 뒤 새 검사로 확인한다. 서버 재시작은 기존 메모리 세션을 삭제한다. 실패 시 위 진단 한 줄만 공유하며 API 키나 원문을 공유하지 않는다. 자동 재시도나 모델 변경으로 요청 오류를 숨기지 않는다.

```powershell
python -m venv backend/.venv
backend/.venv/Scripts/python -m pip install -r backend/requirements.txt
backend/.venv/Scripts/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000 --no-access-log --log-level warning
```

가상환경이 있으면 재생성하지 않는다. Python 3.14.8과 requirements.txt의 잠금 버전으로 검증했다. 단일 worker/프로세스로만 사용한다. 별도 터미널에서 앱을 실행한다.

```powershell
flutter run -d emulator-5554 --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://10.0.2.2:8000
# 로컬 Mock: 서버 전송 없음
flutter run -d emulator-5554 --dart-define=ANALYSIS_MODE=mock
```

API_BASE_URL은 /api/v1 없는 서버 origin이다. ANALYSIS_MODE는 mock/http이며 real은 사용하지 않는다. HTTP는 실제 모델 지원을 의미하지 않는다. 설정 변경은 완전 재시작하고 기기 ID는 flutter devices로 확인한다. [health](http://127.0.0.1:8000/api/v1/health), [OpenAPI UI](http://127.0.0.1:8000/docs), [계약 snapshot](openapi.json).

## 검증

```powershell
backend/.venv/Scripts/python -m pytest backend/tests -q
dart format lib test
flutter analyze
flutter test
# 서버 실행 중 합성 입력 HTTP 검증
flutter test --dart-define=TEST_API_BASE_URL=http://127.0.0.1:8000
flutter build apk --debug --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

기본 flutter test는 live HTTP 6개를 건너뛴다. URL 지정 실행은 합성 PNG/stroke·WAV로 정상/부분/조회 오류/실패/guideline 실패와 취소·프로그램 조회를 검증한다. 잠금 Starlette TestClient/httpx의 deprecation 경고는 테스트 실패가 아니다.

## 데이터와 제한

- 같은 route/Idempotency-Key·payload(파일은 내용 hash)는 동일 리소스, 다르면 409다. 앱은 전송 timeout/연결 오류에 한 번 같은 키로 재전송하며 조회 실패는 같은 job으로 사용자 재시도한다.
- session/attempt/asset/job/키는 메모리 기반이며 세션은 10분 뒤 다음 요청에서 정리한다. 최대 32세션, 종료 DELETE 시도, 재시작 시 초기화다. DB/여러 worker/프로세스 복원은 없다.
- 검증 후 원본은 버리고 receipt·형식 정보·hash만 유지한다. multipart 파일은 요청 종료 시 닫는다. 영구 음성/PNG/stroke 보관·다운로드 endpoint는 없다.
- 본문 13 MiB(생성 JSON 128 KiB), PNG/WAV 각 10 MiB, strokes 2 MiB, metadata 128,000자. WAV PCM16 16 kHz mono, PD 최대 120초/SFT 30초+정지 지연 2초의 개발 규칙이다. 발화/임상 품질 판정이 아니다.
- Android debug HTTP는 10.0.2.2/127.0.0.1/localhost만이며 release는 cleartext를 허용하지 않는다. 실기기에는 승인 HTTPS 주소 또는 별도 호스트 접근 설정이 필요하다. LAN 예외는 debug domain에만 추가한다.
- 인증/HTTPS 배포·보관/동의/운영 준비가 없으므로 비식별 개발 입력·합성 fixture만 사용한다. access log/Dio 원문 로깅은 없고 validation 응답에 입력/경로를 되돌리지 않는다.
- 프로그램은 목록·상세만 제공한다. 앱 시나리오는 completed/partial/error(첫 조회 503 후 동일 job 성공), 서버 테스트용 failed/guideline_error는 모델/LLM 호출이 아니다. 사용자 기기 수동 확인은 별도다.
