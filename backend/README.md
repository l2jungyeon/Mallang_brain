# FastAPI 개발 서버 · Mock 분석과 OpenAI 가이드라인

2026-10-30 사용자 선택 8C로 **실제 OpenAI 요청은 보류**한다. 아래 실호출·인증·네트워크 진단 명령은 재개 후 참고이며 지금 실행하지 않는다. 현재 검증/시연은 `GUIDELINE_MODE=mock`과 합성 provider를 사용한다. 코드 구현과 실제 생성 성공은 구분한다. 선택 1A에 따라 문항은 앱 번들로 공급하고, 일반 사용자 로그인·개인 기록 DB·관리자 웹·외부 운영 배포는 현재 개발 범위에 넣지 않는다. [확정표](../project_resources/development_plan/00_DECISIONS.md).

HTTP/multipart로 입력 형식을 검증하고 fixture 결과를 반환한다. analysis_mode는 항상 mock이다. 선택적으로 OpenAI API가 이 Mock 상태를 설명하는 가이드라인을 생성한다. 실제 선별 모델·ASR·DB·로그인은 없다. 퀴즈 실행은 Flutter에서 별도 회차로 진행한다.

## AWS Bedrock(Claude) 가이드라인 — 2026-11-20

`GUIDELINE_MODE=bedrock` 이면 `backend/app/guideline_bedrock.py` 가 Anthropic SDK(`anthropic[bedrock]`, `AnthropicBedrockMantle`)로 Amazon Bedrock 의 Claude 를 부른다. 기본 모델 `anthropic.claude-opus-5-5`, 거절·권한 오류·모델 없음이면 `BEDROCK_FALLBACK_MODEL`(기본 `anthropic.claude-opus-4-8`)로 한 번 더. 지역 `AWS_REGION`(기본 `ap-northeast-2`).

- 패키지: `backend/requirements-llm.txt` (`anthropic[bedrock]`).
- 자격 증명은 코드·저장소에 두지 않는다. SDK 가 서버의 AWS 자격 증명 체인(EC2 역할 등) 또는 `AWS_BEARER_TOKEN_BEDROCK`(Bedrock API 키)을 찾는다.
- 서버 실행 설정은 `backend/.env`(git 제외)에 둔다. 팀 도구 `mserve`·`mweb` 이 이 파일을 읽는다. uvicorn 을 직접 띄울 때는 환경변수로 넣는다.
- LLM 입력은 `approved_snapshot()` 의 허용 목록뿐이다: 검사별 상태와 출처(`model`/`mock`/`not_submitted`=건너뜀), 정수 척도 점수(`POINT_SCALES`, 현재 CDT 0–5), 고정 한계 문구(`FLAG_NOTES`), 영역 평가 근거, TMT-B·회상 묶음(Q5)의 추가 확인 권고 여부. 확률형 출력(음성 p, Q5 score)·ID·원본은 보내지 않는다.
- 출력 검증: 데이터에 없는 숫자 금지, 예시(mock) 항목엔 예시, 하지 않은 검사·미평가 영역엔 미평가, 진단·질병명 등 금지어.
- 확인: `GUIDELINE_MODE=bedrock backend/.venv/bin/python -m backend.check_guideline` (합성 미평가 상태로 한 번 호출). 2026-11-20 현재 서버 IAM 역할은 Bedrock 이 명시적으로 거부돼 `LLM_PERMISSION_ERROR`.

## OpenAI 가이드라인 연결

### 실패 원인 확인

앱 결과의 오류 코드를 확인한다. 기존 앱은 서로 다른 실패를 같은 문구로 표시했으므로 Flutter Hot Reload 후 현재 결과를 확인할 수 있다. 아래의 세분화된 HTTP 오류 분류는 서버 재시작 후 적용한다. 키를 설정한 서버 터미널에서 재시작하며 키 값이나 원본 요청/응답을 공유하지 않는다.

| 코드 | 의미·조치 |
|---|---|
| LLM_AUTH_ERROR / LLM_PERMISSION_ERROR | 유효한 새 키·프로젝트/API 권한 확인 |
| LLM_QUOTA_EXHAUSTED | API 잔액·결제·프로젝트/조직 사용 한도 확인. 반복 재시도로 해결되지 않음 |
| LLM_RATE_LIMIT | 일시적인 요청 제한. 기다린 뒤 제한된 재시도 |
| LLM_MODEL_UNAVAILABLE / LLM_REQUEST_ERROR | 모델 접근 가능 여부 또는 요청 형식 확인 |
| LLM_TIMEOUT / LLM_CONNECTION_ERROR / LLM_PROVIDER_ERROR | 제한 시간·서버→OpenAI 네트워크·제공업체 실패 확인 |
| LLM_INCOMPLETE / LLM_REFUSED | 답변 미완성·생성 거절. 출력 예산/모델 설정 확인 |
| LLM_INVALID_OUTPUT / LLM_FACT_MISMATCH / LLM_UNSAFE_OUTPUT | 반환된 설명이 형식·검사 상태·표현 검증에서 거부됨. 실제 원인을 확인한 뒤 검증/프롬프트를 보완하며 임의로 검증을 끄지 않음 |

OpenAI 공식 [오류 코드 안내](https://developers.openai.com/api/docs/guides/error-codes)에 따라 429의 일시 제한과 잔액/한도를 구분한다. 서버가 OpenAI 모드라는 사실만으로 개별 생성 성공을 뜻하지 않는다. tool shell의 환경변수와 사용자가 실행한 서버 터미널의 환경변수도 서로 다르다.

### 설정과 실행

프로젝트 루트의 서버용 PowerShell에서 설정한다. 기존 venv를 그대로 사용하며 새 OpenAI SDK 의존성은 없다. 아래 모델은 Structured Outputs 문서의 지원 모델 예시이며 실제 계정의 접근 가능 여부는 별도다. 모델은 환경변수로 바꿀 수 있다. 키를 채팅·Flutter·dart-define·저장소에 넣지 않는다.

```powershell
$openaiSecret = Read-Host 'OpenAI API 키' -AsSecureString
$env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new('', $openaiSecret).Password
$env:OPENAI_MODEL = 'gpt-4o-mini'
$env:GUIDELINE_MODE = 'openai'
backend/.venv/Scripts/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000 --no-access-log --log-level warning
```

별도 앱 터미널에서 다음을 실행한다. 실행 중인 이전 서버/앱은 먼저 종료하고 재실행한다.

```powershell
flutter run -d emulator-5554 --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

검사 결과가 먼저 표시되고 가이드라인 생성 상태가 갱신된다. 성공 시 **OpenAI 생성 가이드라인 · 입력은 Mock 데모 결과**가 보인다. 키/모델이 없으면 LLM_NOT_CONFIGURED, 인증/요청 제한/시간초과/거절/응답 검증 실패는 별도 안전 코드와 정적 안내로 남긴다. 가이드라인만 재시도하며 검사 업로드·점수는 재생성하지 않는다.

기본 GUIDELINE_MODE=mock은 고정 예시를 사용하며 외부 호출이 없다. Flutter ANALYSIS_MODE=mock도 서버에 연결하지 않는다. [.env.example](.env.example)은 설정 이름 참고용이며 자동 로드하지 않는다. 설정 변경은 서버 재시작이 필요하고 기존 메모리 세션은 복원되지 않는다.

OpenAI에는 검사 종류/상태와 영역 ID/상태만 보낸다. 세션/사용자 ID·그림·음성·전사·입력 파일·원문 문항·API 키는 입력 JSON에서 제외한다. 공식 [Responses API/Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)의 strict JSON Schema와 store=false를 사용하고 서버에서 ID·미평가·길이·금지 표현을 추가 검증한다. store=false를 제공업체의 완전 무보관 보장으로 해석하지 않는다. 이런 검사는 임상 검증이나 모든 표현의 의미적 안전 보장이 아니다.

한 job당 자동 생성 한 번, 동시 조회는 같은 작업을 사용한다. 수동 재시도는 Idempotency-Key로 중복을 막고 최초 포함 최대 3회다. 한 요청은 약 42초 이내 제한하며 외부 HTTP를 자동 재시도하지 않는다. 취소/세션 삭제/TTL/서버 종료 시 진행 중인 로컬 요청을 취소한다. 이미 제공업체가 수신한 요청의 원격 취소나 과금 취소는 보장하지 않는다. API 사용 비용은 해당 OpenAI 계정에 발생한다.

## 실행 · 프로젝트 루트 PowerShell

### LLM_REQUEST_ERROR 진단

키 없는 두 경로가 JSON 401이면 기본 연결은 동작한다. 그다음 `backend/.venv/Scripts/python -m backend.check_guideline --auth-only`로 같은 터미널의 키를 사용한 읽기 전용 GET models를 한 번 확인한다. 생성 비용은 없으며 키/모델 목록/응답 원문은 출력하지 않는다. 200은 모델 목록 조회 인증 성공이며 특정 모델의 생성 권한까지 보장하지 않는다. 401은 키 인증 실패, 403은 권한 제한일 수 있다. 인증 요청만 400/non_json이면 인증 헤더와 네트워크 필터를 추가 확인한다. key_shape는 실제 유효성 검증이 아니라 공백/비ASCII 및 키 접두사 중복의 형태 확인이다. 반복 접두사가 true이면 키를 이어 붙이지 않았는지 확인한다. 키 값은 공유하지 않는다.

`reason=non_json`은 응답 본문을 JSON으로 해석하지 못했다는 뜻이며 OpenAI 자체 오류인지 중간 네트워크 응답인지 확정할 수 없다. 먼저 `backend/.venv/Scripts/python -m backend.check_guideline --network-only`로 사용자 터미널의 경로를 확인한다. 이 옵션은 키를 읽거나 전송하지 않으며 생성 호출/비용이 없다. 프록시·인증서 환경변수의 존재 여부만 출력하고 GET models/POST responses에 인증 없는 요청을 보낸다. JSON 401이면 인증 없는 요청에 대한 정상적인 API 응답이다. 400 non_json이 계속되면 VPN/프록시/보안 게이트웨이 등 경로를 점검하되 TLS 검증을 끄거나 보안 설정을 임의로 우회하지 않는다. 이 확인이 성공해도 실제 키·유료 생성 성공을 보장하지 않는다.

앱 검사를 반복하지 않고 확인하려면 키/모델을 설정한 터미널에서 `backend/.venv/Scripts/python -m backend.check_guideline`을 실행한다. 서버가 터미널을 점유 중이면 Ctrl+C 후 실행할 수 있다. 이 명령은 고정된 미평가 데모 상태로 실제 OpenAI 요청을 **한 번** 보내며 API 사용 비용이 발생할 수 있다. 사용자 검사 파일을 읽지 않고 원문 응답/생성문/키를 출력하지 않는다. `guideline_check` 결과와 실패 시 `guideline_provider_rejected` 한 줄만 출력한다. 자동 재시도는 없다. 서버 재시작이나 새 검사 없이 최신 코드로 진단할 수 있다.

진단 로그의 `reason`은 오류 메시지의 고정 패턴을 로컬에서 분류한 힌트다. `schema_rejected`, `unsupported_parameter`, `unsupported_value`, `model_access`, `organization_verification`, `region_restriction`, `quota_or_billing`, `invalid_key`, `context_length`, `invalid_request_format` 등을 표시한다. `non_json`/`unexpected_json`은 응답 형식이 예상과 다르다는 뜻이며 `unclassified`는 아직 원인을 모른다는 뜻이다. 이 힌트를 확정 원인으로 간주하지 않으며 원문은 기록하지 않는다.

이 코드는 제공업체 HTTP 400을 뜻하며 코드만으로 원인을 확정할 수 없다. 서버는 경고 수준에서 `guideline_provider_rejected http_status=400 code=… param=…` 한 줄을 출력한다. code/param은 코드에 정의한 허용 목록만 출력하고 나머지는 `other`로 대체한다. 제공업체 message·요청/응답 원문·키·사용자 입력은 출력하지 않는다. 예를 들어 `code=invalid_json_schema param=text.format.schema`라면 출력 스키마를 확인한다. `other`는 상세 원인이 확인되지 않았다는 뜻이다.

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
