# 03. Flutter ↔ FastAPI API 계약 — 4단계 개발 구현

2026-11-20 현재 계약은 [OpenAPI 스냅샷](../../backend/openapi.json)을 기준으로 확인한다. TMT-B·회상 수치는 파일 파트 없이 `metadata.q5_input`을 사용한다. `q5_result`는 두 검사를 묶어 표시하며 비활성화·입력 누락 등은 미평가 사유로 반환한다. 스냅샷은 `mock|mixed`, 실제 분석 출처가 있는 검사 행은 `analysis_mode: model|mock`를 사용한다. Bedrock과 설명 입력의 허용 목록은 [백엔드 실행 안내](../../backend/README.md)를 참고한다. 아래 날짜별 계약은 변경 이력이다.

## TMT-B 사용자 선택 조기 종료 — 2026-11-29

- `metadata.q5_input.tmt_b_status = early_terminated`를 지원한다. 검사 시도는 수치가 수집된 제출이므로 바깥 `input_status`는 기존대로 `completed`다.
- 조기 종료에는 `tmt_b_elapsed_ms = 300000`(Q5 시간 점수), `tmt_b_actual_elapsed_ms`(확인 시점의 실제 시간, 1–299999ms), 수행 오류 5회 이상, 미연결 노드 1–25개가 필요하다. 기존 완료·시간 초과·중단 입력은 같은 형식으로 받는다.
- Q5는 기존 5개 수치로 추론한다. 성공 응답의 `q5_result.tmt_b_status`로 조기 종료를 식별하며 `quality_flags`에 `tmt_b_early_termination_reference_only`를 포함한다. 이 경우 분류 출력은 참고용으로만 사용한다.

## DB 범위 결정 — 2026-10-30

DB는 콘텐츠만 저장한다. 개인별 검사/활동 이력·수준·가이드라인·익명 수행 통계 저장 API는 개발 범위에서 제외한다. 아래 개인 기록·program-attempts 관련 과거 제안을 구현 대상으로 사용하지 않는다. 현재 분석 생성/조회/취소·세션 삭제 endpoint는 임시 처리 계약으로 유지한다. 선택 1A·2A에 따라 콘텐츠는 개발용 파일/export로 앱에 포함하며 런타임 다운로드용 콘텐츠 API는 추가하지 않는다. 실제 OpenAI 외부 요청은 선택 8C로 보류한다. 이번 문서 변경으로 endpoint·schema·OpenAPI 구현을 바꾸지 않았다. [콘텐츠 DB 계획](../development_plan/07_DATA_AND_PERSISTENCE.md), [확정표](../development_plan/00_DECISIONS.md).

## Mock 결과의 LLM 가이드라인

(2026-11-21) OpenAI 경로는 삭제했다. `GUIDELINE_MODE`는 `mock`(고정 설명)과 `bedrock`(AWS Bedrock의 Claude)만 받는다. 아래 OpenAI 문장은 당시 기록이며 현재 동작은 [backend README](../../backend/README.md)를 따른다. 영역 판정 규칙(`screening_rules_v1`)은 [11_DOMAIN_RULES](../development_plan/11_DOMAIN_RULES.md).

분석 출처 analysis_mode=mock은 유지한다. GUIDELINE_MODE=mock(default)은 고정 예시, openai는 실제 OpenAI Responses 요청을 사용한다. GET health의 guideline_mode가 이를 표시한다. LLM은 서버가 만든 allowlist snapshot(5종 검사 상태, 7영역 상태, 점수 없음)만 받으며 원본·사용자 ID·지표·추천 ID를 보내거나 생성하지 않는다.

GET analyses/{id}는 terminal 검사 결과와 guideline_status=pending을 먼저 반환한다. 앱은 결과를 표시한 채 같은 job을 별도로 조회한다. 생성 성공은 provenance=llm/provider=openai/model/input_analysis_mode=mock/prompt_version/schema_version/analysis_id/result_revision을 서버가 붙인다. 결과의 result_revision과 동일해야 하며 전체→영역→검사 순서의 설명을 표시한다. 검증 실패나 키 누락은 guideline_status=failed/guideline=null/guideline_error_code와 정적 실패 안내다. screening status/tasks/domains/recommendations는 바꾸지 않는다.

POST /api/v1/analyses/{id}/guideline/retry는 빈 JSON과 필수 Idempotency-Key를 사용한다. 같은 키는 같은 receipt(analysis_id/result_revision/guideline_status), pending/succeeded는 새 생성 없이 조회하며 failed만 최대 3회(최초 포함) 생성한다. 모드 미지원/취소/결과 없음은 409, 제한은 429다. 매번 새로운 모델 추론이나 입력 업로드를 만들지 않는다. 취소/삭제 후 늦은 응답은 버린다.

OpenAI 키/모델은 서버 환경에만 두며 계정별 접근·비용·실제 생성은 키 설정 후 확인한다. 입력과 프롬프트/스키마 버전은 backend/app/guidelines.py, 계약 snapshot은 backend/openapi.json을 따른다. 아래 별도 LLM 연결 미구현 설명은 과거 설계이며 이 절이 우선한다.

## 4단계 실제 계약 · 2026-10-16

(2026-11-21 정정) placeholder 경로(PlaceholderScreeningModule)는 삭제했다. 앱은 5종 모두 실제 입력을 받아 CDT·음성은 파일, TMT-B·회상은 `metadata.q5_input` 수치로 같은 session에 보낸다. 건너뛴 검사만 보내지 않고 미평가·건너뜀으로 합친다. 아래 3종 전송 설명은 10-16 당시 기록이다.

실제 구현은 [backend/app](../../backend/app), [OpenAPI snapshot](../../backend/openapi.json), [ApiScreeningModule](../../lib/features/screening/data/api_screening_module.dart)이다. schema_version/API 결과는 1.0, 분석 출처는 mock만 지원한다. 아래 과거 v0.1 예시보다 이 절과 snapshot이 우선한다. 서버/앱 실행은 [backend README](../../backend/README.md)를 따른다.

| 경로 (/api/v1) | 현재 요청/응답 |
|---|---|
| GET /health | status=ok, api_version=1.0, analysis_mode=mock, guideline_mode=mock 또는 bedrock |
| POST /sessions | schema_version, client_session_id, plan_id, expected_task_types, locale=ko-KR, scenario, consent → server session_id |
| POST /sessions/{sid}/attempts | client_attempt_id, task_type, protocol_id, input_status=completed, steps(현재 single 1개) → server attempt_id |
| POST /sessions/{sid}/attempts/{aid}/assets | metadata 문자열 JSON + image/strokes 또는 audio multipart → asset_id와 검증 형식 receipt |
| POST /sessions/{sid}/analyze | schema_version, analysis_mode=mock, attempts의 server attempt_id/task_type/input_status/asset_id → 202 analysis_id/queued |
| GET /analyses/{id} | processing 이후 고정 결과. 결과 attempt_id는 server ID, client_attempt_id는 원래 앱 ID. expected task 목록/plan/session을 검증 |
| POST /analyses/{id}/guideline/retry | 필수 Idempotency-Key, 같은 job/revision의 설명만 재시도. 위 OpenAI 계약 참조 |
| POST /analyses/{id}/cancel | best effort, cancelled |
| DELETE /sessions/{sid} | 204, 메모리 session/attempt/asset/job/키 정리 |
| GET /programs, GET /programs/{id} | 기존 자체 목록/상세 fixture. 프로그램 실행/문항 API는 후속 |

생성에는 Idempotency-Key가 필요하다. 같은 route/key·같은 payload는 같은 리소스, 다르면 409다. 파일 내용 hash도 비교한다. 앱은 전송 timeout/연결 오류에 최대 한 번 같은 키와 새 multipart body로 재전송한다. 생성 응답 유실 시 같은 job ID를 회수하고, 상태 조회 오류는 기존 ID로 사용자 재시도한다. 서버 재시작은 메모리 ID를 잃으므로 새 세션이 필요하다.

업로드 동의는 upload_allowed=true와 consent_version=demo_upload_v1이다. 앱의 전송 동의는 현재 검사 화면에서 시작하는 세션에 적용하며 홈에서 새 검사 안내로 진입하면 초기화된다. 동의 전 입력 bytes를 보내지 않는다. metadata는 TaskAttempt.toMetadataJson에 client_session_id/plan_id를 더한 로컬 입력 envelope다. 중첩 audio_metadata의 session/attempt ID는 client ID를 유지하고 외부 route/analysis에는 server ID를 쓴다. 임시 path는 전송하지 않는다.

검사 3종의 subset/재배열은 expected_task_types 순서대로 처리한다. 현재 protocol은 cdt_1110_v1(2026-11-23, 이전 demo_cdt_v1)/demo_picture_audio_v1/demo_fluency_audio_v1이다. TMT/회상과 real 분석은 거절한다. 입력 receipt·자산·소유 세션/검사/protocol/step을 검증하고 누락 결과는 미평가다.

MIME은 image/png, application/json(strokes), audio/wav. 본문 13 MiB/생성 JSON 128 KiB, 개별 PNG/WAV 10 MiB, strokes 2 MiB, metadata 128,000자다. PNG 640×640·정규화/단조 stroke 시간·완료 획, WAV PCM16 16 kHz mono·실제 header duration/bytes/metadata 일치를 검증한다. PD 최대 120초/SFT 30초+2초는 개발 규칙이며 음성/임상 품질 판정이 아니다.

원본은 검증 후 보관하지 않는다. 서버는 메모리 receipt·형식 정보·hash만 유지하고 multipart 파일을 닫는다. 세션 최대 32개, 10분 TTL(다음 요청에서 정리), 단일 프로세스이며 재시작 복원/DB/인증·배포 준비는 없다. 앱은 upload snapshot과 취소/settle 경계를 사용해 파일 삭제 경합을 처리한다.

오류는 error.code/retryable만 반환하며 원본/검증 입력·민감 경로를 echo하지 않는다. 프로그램 목록·상세는 typed ProgramSummary, 결과는 모델/매핑 버전·limitations·추천을 보존한다. LLM 생성/재조회는 위 OpenAI 계약으로 구현했다. 실패는 guideline_status=failed, guideline=null과 정적 안내이며 검사 결과는 유지한다.

ANALYSIS_MODE=mock|http는 연결 방식이다. http 결과도 analysis_mode=mock이다. API_BASE_URL은 origin이며 /api/v1은 client가 붙인다. 이전 real 설정을 silent Mock으로 바꾸지 않고 설정 오류로 처리한다.

## 과거 제안과 로컬 입력 상세


다음 v0.1 HTTP 예시는 4단계 이전 초안이다. 서버 경로·필수 필드·오류·지원 범위는 위 실제 계약/OpenAPI가 우선하며 program-attempts·실제 모델·배포 정책은 여전히 후속이다.

## 3단계 로컬 오디오 계약 — 서버 미구현

두 음성 검사는 실제 녹음 입력으로 교체했다. 실제 backend/OpenAPI나 확정 수용 형식은 repository에 없다. WAV 선택은 로컬 검증·재생용이며 서버 승인 형식이 아니다. 분석은 fixture이고 전사/점수를 생성하지 않는다.

inputs[].audio_metadata는 아래를 직렬화한다. path/원본 bytes는 포함하지 않는다. AudioCapture.path는 앱 전용 임시 참조이며 서버 asset_id가 아니다.

| 필드 | 의미 |
|---|---|
| session_id / attempt_id / task_type / step_id / phase | 소유 세션·시도·검사·실행 단계; 제출 시 일치 검증 |
| protocol_id / protocol_version / locale | demo_picture_audio_v1 또는 demo_fluency_audio_v1, 버전 1, ko-KR |
| demo_maximum_recording_ms | PD 120000 / SFT 30000 기본값; 임상 기준 아님 |
| stimulus_id / stimulus_version / category_id | PD own_park_scene_v1 / 1, SFT demo_animals_v1; 해당하지 않으면 null |
| requested | PCM16 WAV, 16000 Hz, mono 요청값; duration_ms null, verification=requested |
| recorder_reported | 조정 callback의 config. 없으면 값 null / not_reported. 실제 파일 확인으로 간주하지 않음 |
| file_verified | RIFF/fmt/data 확인 codec/container/sample_rate_hz/channels/duration_ms; verification=verified_from_file_header |
| byte_length | 전체 파일 bytes 길이 |
| started_session_elapsed_ms / stopped_session_elapsed_ms | 녹음 시작 성공 / 정지 요청, 세션 기준 monotonic ms |
| capture_elapsed_ms | 위 시각 차이; 파일 재생 길이와 별도 |
| duration_source / stop_reason / quality_flags | wav_header_frames, manual/time_limit/maximum, demo_protocol/mock_analysis/개발 제한 flag |

로컬 기준: 파일 존재, RIFF 길이·chunk 경계·PCM tag 1·16 bit·block align·byte rate·data 길이, 요청과 동일한 sample rate/channels, 양수 header duration. header-only/빈 data/잘림/설정 불일치는 invalid다. 최대 10 MiB, duration은 protocol 최대+2초까지만 허용한다. 2초는 정지/encoder 지연의 개발용 여유이며 임상 threshold가 아니다. 무음 파일도 구조상 유효할 수 있다. 음성 품질과 서버/모델 유효성은 판단하지 않는다.

PD는 수동 정지가 기본이고 최대 시간은 자원 제한이다. SFT도 수동 조기 정지가 가능한 데모이며 stop_reason·실제 elapsed를 보존한다. 임상 수행으로 인정하거나 채점하지 않는다. 자동 시간 정지도 사용자 제출 전에는 단계를 완료하지 않는다.

completed는 유효 capture와 단일 attempt/step 기록을 요구한다. 재녹음·중단·invalid는 우회 완료하지 않는다. submit/getStatus/cancel은 유지하고 Mock.submit도 audio identity/step/protocol 일치를 검사한다. 실제 multipart/동의/서버 수용 규칙은 후속 단계에서 확정한다.

## 2.5단계 로컬 계약 확장 — 서버 미구현

`ScreeningModule.submit/getStatus/cancel` 경계는 유지한다. `SessionInput.toMetadataJson()`은 로컬 metadata serializer이며 HTTP 업로드 구현은 아니다. PNG는 기존 attempt의 메모리 bytes, stroke JSON은 같은 attempt의 snapshot으로 유지한다.

관계: session_id → plan_id → task_type별 attempt_id → steps[].step_id/phase. attempt의 protocol_id는 검사 protocol이며, 동일 검사의 모든 단계는 같은 protocol을 사용한다. 현재 Dart의 `SessionInput.protocolId`는 기존 호환 필드로 plan ID를 보관하며 serializer는 `plan_id`로 출력한다. 기본 session 계획은 demo_three_tasks_v1, CDT 검사 protocol은 cdt_1110_v1이다. CDT 업로드 metadata 에는 선택 필드 `motor_check`(연습 결과: policy·status·attempts·smoothing·circle/line 점수)와 `quality_flags`(`smoothing_applied`, `motor_check_failed`, `motor_check_skipped` 등)가 들어갈 수 있다. `motor_check_failed`면 실제 CDT 분석기는 `insufficient_data`로 점수 없이 돌려준다.

```json
{
  "schema_version": "1.0",
  "session_id": "structural_demo_session",
  "plan_id": "demo_five_tasks_structure_v1",
  "analysis_mode": "mock",
  "expected_task_types": ["delayed_recall"],
  "inputs": [{
    "attempt_id": "structural_demo_recall_attempt",
    "task_type": "delayed_recall",
    "protocol_id": "demo_delayed_recall_v1",
    "input_status": "completed",
    "steps": [
      {"step_id": "delayed_recall_learning", "phase": "learning", "started_elapsed_ms": 0, "ended_elapsed_ms": 100, "input_status": "completed"},
      {"step_id": "delayed_recall_recall", "phase": "recall", "started_elapsed_ms": 1100, "ended_elapsed_ms": 1150, "input_status": "completed"}
    ],
    "delay_timing": {"learning_completed_elapsed_ms": 100, "recall_started_elapsed_ms": 1100, "actual_delay_ms": 1000, "out_of_range": null}
  }]
}
```

위 숫자는 구조 예시이고 단어·임상 시간·점수 설정이 아니다. 실제 확장 계획은 다섯 검사 입력을 묶지만 아직 제출 불가다. Mock은 현재 지원하는 3종 이외의 입력을 거부한다. 단계 수만큼 task_result를 생성하지 않는다.

입력 상태 collecting/completed/interrupted/skipped/invalid와 분석 상태는 별개다. 결과 JSON의 `expected_task_types`는 계획의 고유 검사 목록이다. schema 1.0에 선택 필드로 추가하며 기존 결과는 필드가 없으면 수신한 task 목록을 사용한다. 서버 연동 시 선택 계획과 함께 전달·검증해야 한다. completed/partial fixture와 Mock은 이 필드를 제공한다. 누락된 결과는 `not_evaluated`, attempt_id/raw_score/max_score null로 보완해 partial로 표시한다. 기본 계획의 지연 회상·속도·주의 영역은 supporting result가 없어 미평가로 남는다. 확장 fixture 파싱 지원은 확장 검사의 실제 분석 지원을 의미하지 않는다.

이 API는 발표 자료에 구현돼 있다는 뜻이 아니다. FastAPI 팀과 합의할 초안이다. 모델 출력이 바뀌면 adapter를 바꾸고 Flutter의 UI 계약을 안정적으로 유지한다. 초기 Flutter Mock은 같은 결과 구조를 사용한다.

## 1. 엔드포인트

기본 경로 `/api/v1`. JSON은 snake_case. ID는 문자열. 서버 시각은 UTC ISO 8601, 수행 시간·stroke 시각은 ms. 클라이언트 시간은 참고이며 서버가 수신 시각도 기록한다.

| Method / path | 입력 | 성공 응답 |
|---|---|---|
| GET /health | 없음 | 200, status·api_version |
| POST /sessions | schema_version, protocol_id, locale, consent, client_session_id | 201, session_id |
| POST /sessions/{id}/attempts | task_type, client_attempt_id, protocol_id | 201, attempt_id |
| POST /sessions/{id}/attempts/{attempt_id}/assets | multipart: metadata JSON, image+strokes 또는 audio | 201, asset_id, received metadata |
| POST /sessions/{id}/analyze | schema_version, attempts [{attempt_id, task_type, input_status, asset_id}], analysis_mode | 202, analysis_id, status |
| GET /analyses/{analysis_id} | 없음 | 200, 상태 또는 아래 결과 |
| POST /analyses/{analysis_id}/cancel | 없음 | 200, 서버가 수락한 상태; best effort |
| GET /programs?domain_id=... | 선택 domain_id | 200, 프로그램 목록 |
| GET /programs/{program_id} | 없음 | 200, 프로그램 상세 |
| POST /sessions/{id}/program-attempts | program_id, attempt_id, metrics | 201, saved; 후속 기록 기능 |
| DELETE /sessions/{id} | 없음 | 204, 작업·입력·결과 삭제 정책에 따라 처리 |

첫 단계에서 이 서버를 만들 필요는 없다. 초기 API 연동 단계는 health, sessions, attempts, assets, analyze, 조회, programs 범위를 우선한다. 삭제·소유권·보관 정책이 구현되기 전에는 개발용 비식별 fixture로만 E2E를 수행한다.

## 2. 세션·입력 생성

세션 consent에는 upload_allowed와 consent_version을 포함한다. Flutter 메모리 Mock은 서버 세션을 만들지 않는다. 백엔드에서 real 모드 및 업로드 동의 여부를 검증한다.

한 attempt는 하나의 task와 protocol에 속한다. 업로드 요청 metadata는 attempt와 일치해야 한다. multipart JSON을 문자열 field로 전달하는 경우 field 이름·파싱 방식을 OpenAPI에 명시한다.

CDT metadata 예:

```json
{
  "schema_version": "1.0",
  "protocol_id": "cdt_1110_v1",
  "task_type": "clock_drawing",
  "duration_ms": 45000,
  "canvas": {"logical_width": 320, "logical_height": 320, "export_width": 640, "export_height": 640},
  "coordinate_space": "normalized_0_1",
  "timestamp_origin": "task_start_monotonic_ms",
  "quality_flags": ["demo_protocol"]
}
```

별도 `strokes` 파일 예:

```json
{
  "strokes": [{
    "stroke_id": "stroke_1",
    "points": [
      {"x": 0.5, "y": 0.1, "elapsed_ms": 1200, "event": "down"},
      {"x": 0.55, "y": 0.12, "elapsed_ms": 1250, "event": "move"},
      {"x": 0.56, "y": 0.13, "elapsed_ms": 1280, "event": "up"}
    ]
  }]
}
```

숫자·시간은 payload 예시로서 검사 규준이 아니다. image는 실제 PNG bytes, strokes는 UTF-8 JSON 파일이다. 입력 예시는 축약됐으며 실제 canvas는 유효한 그림 입력을 요구한다.

음성 metadata 공통: task_type, protocol_id, locale, duration_ms, codec, sample_rate_hz, channels, stimulus_id(그림 설명), category_id(유창성), quality_flags. 서버가 허용하는 codec·최대 파일 크기·최대 시간은 확정하여 OpenAPI와 앱 설정에 동일하게 반영한다.

## 3. 분석 요청

```json
{
  "schema_version": "1.0",
  "analysis_mode": "real",
  "attempts": [
    {"attempt_id": "attempt_cdt_1", "task_type": "clock_drawing", "input_status": "completed", "asset_id": "asset_cdt_1"},
    {"attempt_id": "attempt_pd_1", "task_type": "picture_description", "input_status": "completed", "asset_id": "asset_pd_1"},
    {"attempt_id": "attempt_sft_1", "task_type": "semantic_fluency", "input_status": "completed", "asset_id": "asset_sft_1"}
  ]
}
```

스킵·중단·invalid attempt는 asset_id가 null일 수 있다. completed는 유효한 asset이 필요하다. server는 task/protocol/소유 session 일치를 검증한다. 클라이언트는 raw score를 서버에 제출하지 않는다.

세션·attempt·업로드·analyze 생성에는 `Idempotency-Key`를 사용한다. 같은 key·같은 body는 같은 리소스를 반환하고, 같은 key·다른 body는 409로 거절한다. 시간 초과 후 재시도는 동일 key를 사용한다. 서버 구현이 없으면 이를 보장한다고 보고하지 않는다.

## 4. 상태·결과 fixture 예시

아래는 **Mock 완료 결과**다. `level`은 데모 해석이며 임상 threshold가 아니다. 초기 3검사에 대응하지 않는 영역은 미평가다.

```json
{
  "schema_version": "1.0",
  "session_id": "demo_session_001",
  "analysis_id": "demo_analysis_001",
  "analysis_mode": "mock",
  "status": "succeeded",
  "protocol_id": "demo_three_tasks_v1",
  "task_results": [
    {"attempt_id": "demo_cdt_1", "task_type": "clock_drawing", "status": "succeeded", "scoring_system": "demo_only", "raw_score": null, "max_score": null, "metrics": {}, "quality_flags": ["mock_analysis"], "model_version": "mock_v1"},
    {"attempt_id": "demo_pd_1", "task_type": "picture_description", "status": "succeeded", "scoring_system": "demo_only", "raw_score": null, "max_score": null, "metrics": {}, "quality_flags": ["mock_analysis"], "model_version": "mock_v1"},
    {"attempt_id": "demo_sft_1", "task_type": "semantic_fluency", "status": "succeeded", "scoring_system": "demo_only", "raw_score": null, "max_score": null, "metrics": {}, "quality_flags": ["mock_analysis"], "model_version": "mock_v1"}
  ],
  "domains": [
    {"domain_id": "visuospatial", "status": "evaluated", "level": "demo_practice_suggested", "supporting_tasks": ["clock_drawing"], "limitations": ["실제 모델 분석이 아닙니다."], "mapping_version": "demo_v1"},
    {"domain_id": "executive_function", "status": "evaluated", "level": "demo_example", "supporting_tasks": ["clock_drawing", "semantic_fluency"], "limitations": ["데모 매핑입니다."], "mapping_version": "demo_v1"},
    {"domain_id": "language", "status": "evaluated", "level": "demo_example", "supporting_tasks": ["picture_description", "semantic_fluency"], "limitations": ["데모 매핑입니다."], "mapping_version": "demo_v1"},
    {"domain_id": "semantic_memory", "status": "evaluated", "level": "demo_example", "supporting_tasks": ["semantic_fluency"], "limitations": ["데모 매핑입니다."], "mapping_version": "demo_v1"},
    {"domain_id": "episodic_memory", "status": "not_evaluated", "level": null, "supporting_tasks": [], "limitations": ["지연 회상 검사를 수행하지 않았습니다."], "mapping_version": "demo_v1"},
    {"domain_id": "processing_speed", "status": "not_evaluated", "level": null, "supporting_tasks": [], "limitations": ["이 세션에서는 평가하지 않았습니다."], "mapping_version": "demo_v1"},
    {"domain_id": "attention", "status": "not_evaluated", "level": null, "supporting_tasks": [], "limitations": ["이 세션에서는 평가하지 않았습니다."], "mapping_version": "demo_v1"}
  ],
  "guideline_status": "succeeded",
  "guideline": {
    "overall_summary": "화면 흐름 확인을 위한 데모 결과입니다.",
    "domain_guidance": [{"domain_id": "visuospatial", "text": "도형 위치 찾기 활동을 예시로 제공합니다."}],
    "task_notes": [],
    "limitations": ["개인의 인지 상태를 평가한 결과가 아닙니다."],
    "next_steps": ["예시 인지 활동을 실행해 볼 수 있습니다."],
    "provenance": "mock"
  },
  "recommendations": [{"program_id": "demo_shape_match_01", "domain_ids": ["visuospatial"], "reason": "데모 시공간 영역 활동 예시"}]
}
```

실제 결과는 scoring_system 예를 `nhats_ordinal_0_5`로 명시하고, 실제 adapter가 제공한 score만 포함한다. `raw_score=null`은 0점이 아니다. 임상 검증·규준이 없으면 실제 domain level도 null로 두고 limitations에 사유를 넣을 수 있다.

jobStatus `partial`은 일부 task가 실패하거나 데이터 부족일 때 사용한다. LLM만 실패하면 검사 결과는 유지한다. 초기 후속 연결 정책은 현재 UI와 맞춰 guideline_status=failed, guideline=null과 앱의 정적 실패 안내를 사용한다. 나중에 template 본문을 서버에서 반환하려면 출처·상태·표시 계약과 테스트를 함께 바꾼다. LLM 실패가 검사 결과를 소거해서는 안 된다.

## 5. 오류와 polling

```json
{"error": {"code": "AUDIO_TOO_SHORT", "message": "녹음 입력이 부족합니다.", "retryable": false, "request_id": "req_example", "task_type": "semantic_fluency"}}
```

필요한 오류: INVALID_INPUT(400), UNAUTHORIZED(401), FORBIDDEN(403), NOT_FOUND(404), IDEMPOTENCY_CONFLICT(409), FILE_TOO_LARGE(413), UNSUPPORTED_MEDIA(415), VALIDATION_ERROR(422), RATE_LIMITED(429), MODEL_UNAVAILABLE(503). 입력 부족은 task insufficient_data로 반환할지 업로드 validation error로 거절할지 경계를 명시한다.

개발용 polling 제안: 1초 시작, 이후 최대 5초 간격; 총 대기 예산 120초 설정값. 이는 UX용 초기값이며 모델 latency 측정 뒤 조정한다. timeout은 서버 실패 확정이 아니다. 기존 analysis_id를 유지하고 '상태 다시 확인'을 제공한다. HTTP 재시도는 retryable 오류와 연결 문제에 한정하며 Retry-After가 있으면 따른다. 취소·화면 이탈 시 polling을 정리한다.

## 6. 프로그램 계약과 LLM 규칙

프로그램은 id, domain_ids, locale, title, instructions, difficulty, estimated_duration_sec, stimulus, version을 제공한다. stimulus는 실행 renderer가 지원하는 type과 검증된 data를 담는다. 알 수 없는 type은 실행 불가로 처리한다.

LLM에는 서버에서 승인한 구조화 결과와 필요한 최소 문맥만 준다. 전체→영역별→검사별 순서, 진단 확정 표현 금지, 신뢰도 부재·데이터 부족 설명, 과도한 호전 약속 금지 규칙을 적용한다. 사용자 발화가 포함된다면 신뢰하지 않는 데이터로 취급하고 결과 JSON schema를 검증한다. LLM은 점수·진단·임상 임계값을 만들어내는 역할이 아니다.

## 7. 배포 전 추가 계약

인증·session 소유권, 전송 HTTPS, 서버 보관 기간, 삭제 범위·백업 처리, 개인 데이터 접근 제어, raw data 없는 관측성, 한국어 모델·protocol 검증을 확정해야 한다. 인증이 없는 로컬 개발 서버를 실제 사용자 공개 서비스로 간주하지 않는다.

## 8. 2단계 로컬 CDT 입력 — 2026-10-09

현재 서버/API는 없다. `CdtCapture`가 image PNG bytes와 UTF-8로 직렬화 가능한 strokesJson을 같은 attempt_id로 묶는다.
metadata에는 기존 CDT 예시의 schema_version/protocol_id/task_type/duration_ms/canvas/coordinate_space/timestamp_origin/quality_flags를 사용한다.
추가로 attempt_id, canvas의 background_argb/ink_argb/stroke_width_logical, 각 stroke의 status를 포함한다.
각 point는 x/y/elapsed_ms/event와 선택적 정규화 pressure를 가진다. stroke status는 completed/cancelled이며 완료 제출에는 collecting 획이 없다.
cancelled 획을 raw stroke JSON에 보존하되 PNG 렌더링에는 쓰지 않는다. 크기는 표시된 논리 canvas와 실제 export 크기다.

이 절은 2단계 당시 CDT 경계 기록이며 서버 asset_id나 업로드 완료를 의미하지 않는다. 현재 음성 두 검사는 위 3단계 로컬 오디오 계약으로 교체됐다.
후속 API 단계에서 세션·attempt 매핑, 동의, 실제 multipart bytes, completed/asset 검증과 서버 계약 정합성을 별도로 구현해야 한다.

## 9. 세 모듈 연결 시 계약 보완 — 후속 제안

상세 책임과 도입 순서는 [모듈 연결 설계](06_MODULE_INTEGRATION.md)를 따른다. 현재 서버/HTTP/LLM/프로그램 실행이 구현됐다는 뜻이 아니다.

- 연결 방식과 분석 출처를 구분한다. HTTP fixture는 mock이며 실제 결과를 mock으로 재표기해 현재 파서를 통과시키지 않는다. 실제 모드 지원과 검사별 provenance/버전·score 체계·limitations를 파서/타입에 보존한다.
- recommendations의 program_id/domain_ids/reason과 추천 규칙 버전을 타입에 보존해 프로그램 목록에 전달한다. 허용 카탈로그의 ID만 사용하고 미평가 영역은 개인 추천 근거로 바꾸지 않는다. 프로그램 조회는 기존 목록/상세 경로를 우선 재사용한다.
- 콘텐츠 공급은 dataset/program/item·stimulus schema/version/locale·출처·지원 renderer를 연결한다. 서버 내부 정답과 앱 표시 payload를 구분한다. 활동 attempt/response/summary는 screening attempts/score와 별도다. 상세 필드·문항 조회/기록 경로는 6단계에서 합의한다.
- guideline의 설명 필드를 검증된 typed 계약으로 옮기고 서버가 provenance/provider/model/prompt/schema 버전과 analysis/result 참조를 붙인다. LLM은 score/진단/추천 ID를 새로 생성하지 않는다.
- 분석 결과가 terminal인 뒤 guideline pending을 독립 갱신하려면 별도 재조회/재시도 계약이 필요하다. 현재 controller polling은 결과 수신 후 종료한다. 구체 endpoint와 result revision·중복/캐시 정책은 5단계 구현 때 확정한다.
- 모든 계약 추가는 앱/서버 serializer·fixture·파서·UI·테스트와 함께 반영한다. 현재 1.0과의 호환/비호환 변경을 구분한다.

### 제공 퀴즈 패키지의 프로그램 계약 — 후속 구현

cognitive_health_data/references/domain_index.json은 source 자원 인덱스이며 /programs 응답으로 그대로 쓰지 않는다. [06 문서](06_MODULE_INTEGRATION.md)에 확인한 원문 포맷·alias·demo payload를 기준으로 typed catalog를 만든다. 아래는 제안 필드이고 실제 endpoint/serializer는 아직 없다.

- program_id/program_version, domain_ids, source_domain_code, content_mapping_version, locale, stimulus type/schema version과 executable capability를 보존한다. 첫 제안 ID practice_matrix_rotation_ko_v1은 기존 demo_shape_match_01과 별개다. 추천·목록·상세의 ID를 함께 맞춘다.
- item_id/item_version, dataset/source_revision/source_ref·원문 hash·변환/한국어 검수 버전·품질/라이선스 상태를 기록한다. source_ref는 원본의 안정된 상대 참조이며 앱 임시 path나 임의 파일 열기 명령이 아니다.
- Analogy stem/choice의 쌍·prefix·가변 보기 수와 0 기반 answer, Trivia question/choices/answer_text를 renderer별 payload/option ID로 변환한다. 원문 정답/추적 정보와 사용자 표시 payload를 구분하고 품질 flag 문항은 검수 전 실행 카탈로그에서 제외한다.
- memory/rt 등 동적 과제는 phase·활동 demo protocol·seed/실제 자극·응답 시각과 실패/중단 상태를 추가한다. 고정 객관식 정답표로 처리하지 않는다. 활동 reaction_ms는 stimulus onset 기준이고 elapsed_ms는 정의한 활동 phase 기준이며 screening 시각과 별도다.
- 첫 2문항은 로컬 소량 콘텐츠 또는 기존 프로그램 상세 조회 경계로 공급한다. 대량 원문은 검수/변환 후 필요 묶음만 페이지/버전으로 공급한다. 세부 envelope·정답 공개/채점·추가 조회 경로는 6단계에서 합의한다.

13개 browser trial·59,388행 확보와 Flutter 실행/서버 공급은 별개다. LLM에는 승인된 program_id/설명만 보내며 원문 전체나 정답표로 임의 문항/점수/추천을 생성하지 않는다.
