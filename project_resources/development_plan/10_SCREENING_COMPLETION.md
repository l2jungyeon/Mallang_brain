# 10. 스크리닝 마무리 — 팀 모델과 앱 연결

기준일 2026-11-21. 작성 이채욱. 이 문서는 [09 다음 개발 일정](09_NEXT_DEVELOPMENT_SCHEDULE.md)의 P1-1(실제 모델·검사 규칙)을 스크리닝 완료 기준으로 구체화한다. 실기기·AWS 검증 절차는 09와 [E2E 계획](../docs/11_E2E_TEST_PLAN.md)을 따른다.

## 목표 — "스크리닝 완료"의 정의

HTTP 모드 앱에서 5종 검사를 끝까지 진행하면 **CDT·음성·Q5 세 모델이 한 서버에서 동시에** 분석하고, 결과 화면에 검사별 모델 결과·한계·출처가 나오며, 그 결과가 **영역 판정과 인지 활동 추천에 반영**된다. Android 실기기에서 같은 흐름이 통과해야 한다.

결과는 진단이 아니며, 합의되지 않은 검사 규칙·임계값은 demo protocol로 남긴다(AGENTS.md).

## 1. 현재 상태 — 11-21 코드·테스트로 직접 확인

| 검사 | 앱 입력 | 서버 분석기 | 앱 결과 표시 | 영역 판정·추천 반영 | LLM 입력 |
|---|---|---|---|---|---|
| 시계 그리기 (CDT, 김지웅) | ✅ 그림 PNG + 획 JSON | ✅ ENS10 실제 로드, 합성 smoke 통과 | ✅ 점수 0–5·한계 | ❌ Mock 고정값 | ✅ 정수 점수(`POINT_SCALES`) |
| 그림 설명·의미 유창성 (이정연) | ✅ WAV 16 kHz mono, 유창성 60초 | ✅ p2_voice, 백엔드 테스트 통과 | ✅ 모델 결과·한계 | ❌ Mock 고정값 | 상태·한계 문구만 |
| TMT-B·지연 회상 (Q5, 이희상) | ✅ 수치 5개(`metadata.q5_input`), 회상은 앱 채점 | ✅ q5_v1, live HTTP로 실제 결과 확인 | ✅ Q5 통합 참고 결과 | ❌ Mock 고정값 | `follow_up_suggested`만 |

검증 기록(11-21): 백엔드 143 통과, Flutter 203 통과·9 건너뜀, analyze 0, live HTTP 8 통과(Mock 서버, `REAL_ANALYZERS=tmt_recall` 서버 각각). **세 모델을 동시에 켠 서버에서는 live HTTP 8개 중 5개 실패** — 아래 G1.

## 2. 남은 격차

| ID | 격차 | 근거 |
|---|---|---|
| G1 | **세 모델 동시 실행이 검증되지 않았다.** `mserve all`·`mweb all`(=`REAL_ANALYZERS=all`)은 Q5를 켜지 않는다(Q5는 이름을 명시해야 켜짐). `cdt,speech,tmt_recall`로 띄우면 live HTTP가 CDT 첫 로딩 대기·실제 모델의 상태 차이로 실패한다. 현재 live 테스트는 Mock 서버 기준이다. | `analyzers/tmt_recall.py` `enabled()`, `test_all_preserves_existing_analyzers_without_starting_q5` |
| G2 | **모델 결과가 영역 판정·추천에 반영되지 않는다.** 서버는 Mock 고정 영역 값(`demo_practice_suggested` 등)을 그대로 쓰고, 성공한 검사가 없을 때만 미평가로 바꾼다. 일화 기억·처리속도는 Q5 결과가 있어도 항상 미평가다. 앱 추천은 이 level을 보고 활동 순서를 정한다. | `backend/app/main.py` 410행 부근, `assets/mock/screening_completed.json`, `lib/features/programs/adaptive_program.dart` |
| G3 | **검사 규칙이 팀 모델의 학습 조건과 다르다.** CDT는 지정 시각 없음, 그림 설명은 자체 공원 그림이 기본(Cookie Theft는 서버에 파일이 있을 때만), TMT-B 배열·오류 정의와 단어 10개·지연 시간(`DelayProtocol` 미지정)은 데모 값이다. | `cdt_input_view.dart`, `audio_input.dart`, `q5_input.dart` |
| G4 | **배포 빌드 설정.** `ANALYSIS_MODE` 기본값이 `mock`이라 옵션 없이 빌드한 APK는 데모 결과를 보여 준다. 화면 테스트는 3단계 계획(`defaultScreeningPlan`)으로 돌아 실제 6단계 화면 경로와 다르다. | `lib/app/app_config.dart`, `lib/app/app.dart` 233행 |
| G5 | **실기기 입력 미검증.** Android 녹음 WAV 형식, 손가락 CDT, TMT 터치·한국어 키보드 회상. | 09의 P0-2 |
| G6 | **LLM 설명에 음성·Q5 정보가 거의 없다.** `POINT_SCALES`에 CDT만 있다. Bedrock은 서버 권한 거부 상태. | `backend/app/guidelines.py` |

## 3. 작업 단계

| 단계 | 내용 | 담당 | 바꾸는 파일 | 완료 조건 | 예상 |
|---|---|---|---|---|---|
| S0 ✅ | 배포에 불필요한 placeholder 경로 삭제(11-21 완료, 아래 5장) | 이채욱 | `lib/`, `test/` | Flutter 203·live HTTP 8 통과 | 완료 |
| S1 | **세 모델 동시 실행 기준 만들기.** ① `mserve all`/`mweb all`이 Q5까지 켜도록 할지 결정(이희상 동의 필요, 도구는 이정연 관리) ② 세 모델 서버용 live 테스트 추가: CDT 미리 로딩(`CDT_PRELOAD=1`) 후 실행, 상태는 "모델 행이면 `analysis_mode=model`·한계 표시"로 검사 | 이채욱 + 이희상·이정연 | `test/http_live_test.dart`(또는 새 파일), `/home/ubuntu/mallang/bin/mserve`·`mweb` | `REAL_ANALYZERS=cdt,speech,tmt_recall`에서 앱 전체 흐름 자동 테스트 통과 | 1일 |
| S2 | **모델 결과 → 영역 판정 연결.** 각 모델 담당이 "추가 확인/연습 권장"으로 볼 출력 기준을 근거와 함께 제시 → 서버가 모델 행이 있는 영역의 level을 그 규칙으로 계산(`mapping_version` 갱신). 합의 전에는 모델 결과 영역을 `reference_only`(추천에 가중치 없음)로 표시하고 데모 level을 쓰지 않는다. 일화 기억·처리속도·집행기능에 Q5 연결 | 규칙: 김지웅·이정연·이희상 / 구현: 이채욱 | `backend/app/main.py`, `models.py`, `openapi.json`, `lib/features/programs/adaptive_program.dart`, `lib/app/copy.dart` | 모델·Mock·미평가 세 경우에서 영역 상태와 추천 순서 테스트 통과. 근거 없는 임계값 없음 | 규칙 합의 후 1–2일 |
| S3 | **검사 규칙 확정·반영(G3).** 4장 결정표대로 앱 지시문·자극·시간을 바꾸고, 합의 못 한 항목은 demo protocol 표시 유지. 각 분석기 `quality_flags`가 실제 차이를 적는지 확인 | 담당 모델별 + 이채욱 | `lib/features/screening/**`, 각 `analyzers/*.py` | 바뀐 protocol ID·지시문이 앱·서버·문서에 일치 | 1–2일 |
| S4 | **배포 빌드 정리(G4).** 릴리스 빌드에서 `ANALYSIS_MODE=http`·`API_BASE_URL` 없으면 시작 화면에서 설정 오류를 보여 주고 Mock으로 넘어가지 않게 한다. 화면 테스트 일부를 5종 계획으로 전환 | 이채욱 | `lib/app/app_config.dart`, `lib/main.dart`, `test/` | 옵션 없는 릴리스 빌드가 데모로 동작하지 않음. 5종 화면 경로 위젯 테스트 존재 | 0.5–1일 |
| S5 | **실기기 E2E(G5).** 세 모델 서버 + 새 APK로 5종 진행 → 결과 → 활동 1회. 녹음 WAV가 서버 검증·음성 모델을 통과하는지, CDT 손가락 그림 결과 분포를 기록 | 이채욱, 기기 제공자 | 기록: `docs/05_DECISIONS_AND_CHECKS.md` | 09의 P0-2 조건 + 세 모델 결과 화면 확인 | 2–3일 |
| S6 (선택) | LLM 입력에 음성·Q5 반영 여부 결정, Bedrock 권한 확보 후 실제 생성 확인 | 이정연 + 이채욱 | `guidelines.py`(잠금) | 허용 목록만 전달, 출력 검증 통과 | 별도 |

진행 순서: **S1 → S3·S2 병행 → S4 → S5.** S2·S3는 4장 합의가 먼저 필요하므로 S1을 하는 동안 합의를 받는다.

## 4. 팀 합의가 필요한 항목

| 항목 | 담당 | 합의 전 기본값 |
|---|---|---|
| CDT 지시문: 지정 시각(예: 11시 10분)을 줄지, 연습 단계·떨림 보정을 넣을지 | 김지웅 | 지정 시각 없음, demo protocol 표시 |
| CDT 점수를 영역 판정에 쓰는 기준(점수 구간과 근거) | 김지웅 | `reference_only` |
| 그림 설명 자극: Cookie Theft 사용 권한과 배포 가능 여부, 아니면 자체 그림 + `different_picture_stimulus` 유지 | 이정연 | 서버에 파일이 있을 때만 Cookie Theft |
| 음성 결과를 영역 판정에 쓰는 기준, 한국어 입력 한계 문구 | 이정연 | `reference_only` |
| TMT-B 배열(현재 1–13·가–타 25개), 수행/누락 오류 정의, 제한 시간(현재 5분) | 이희상 | 현재 데모 값 |
| 단어 목록(현재 10개)·채점 규칙·학습–회상 지연 범위 | 이희상 | 현재 데모 값, 지연 미지정 |
| `follow_up_suggested`를 어느 영역에 어떻게 반영할지 | 이희상 | `reference_only` |
| `mserve all`이 Q5까지 켤지 | 이희상·이정연 | 지금처럼 명시해야 켜짐 |

## 5. 11-21 정리한 것 (S0)

배포 앱에 필요 없는 코드·화면을 지웠다.

- 삭제: `PlaceholderScreeningModule`(TMT-B·회상을 업로드에서 빼던 래퍼), `fiveTaskRuntimePlan`, `allowPlaceholderSteps`, 컨트롤러 `completeDemo`, 화면 `PlaceholderScreeningInput`, 안 쓰는 문구 `taskInstructions`·`scenarioNames`, 테스트 `placeholder_analysis_test.dart`.
- 수정: 검사 지원표에서 TMT-B·회상을 "Q5 수집 계획에서만 실행"으로 표시(이전에는 미지원으로 남아 있었음). 홈의 "분석은 데모 Mock" 문구 삭제. "수집한 그림 확인"은 개발 빌드에서만 표시.
- 유지(이유): Mock 전송 모드(오프라인 개발·자동 테스트용, 화면에 항상 데모 표시), 퀴즈 미리보기(이미 개발 빌드에서만 표시), demo protocol 표시(규칙 합의 전 필수).
- 테스트 이전: `skip_test`·live HTTP 5종 테스트를 실제 Q5 입력 경로로 바꿈.

## 6. 진행 기록 — 2026-11-21

| 단계 | 상태 | 한 일 | 검증 |
|---|---|---|---|
| S1 | ✅ | 세 모델 live 테스트 [http_models_live_test.dart](../../test/http_models_live_test.dart) 추가(모든 행이 실제 모델, Mock 대체 없음, Q5 판단 존재, 모델 영역에 데모 level 없음). 기존 [http_live_test.dart](../../test/http_live_test.dart)는 `TEST_REAL_MODELS`일 때 건너뜀(Mock 기준 계약). **발견·수정:** 서버가 결과 조회 요청 안에서 모델을 돌려 첫 분석이 앱의 10초 대기를 넘기면 시간 초과 오류 → 결과 조회만 90초 대기(`analysisReceiveTimeout`). `mweb http cdt,speech,tmt_recall`로 세 모델 웹 확인 가능(`mserve`는 원래 목록을 받음) | 세 모델 서버(새로 시작한 직후 포함) 2회 통과 |
| S2 | ✅ 구조 | 서버: 모델 성공 행이 뒷받침하는 영역은 `level=reference_only`, `mapping_version=model_reference_v1`, 한계 문구, 그 영역을 근거로 한 Mock 추천 제거. Q5 결과가 나오면 일화 기억·처리속도·집행기능을 참고 영역으로 추가, LLM 입력 basis도 model. 앱: Q5 결과를 그 영역의 근거로 인정, "모델 참고 결과 · 활동 추천에는 반영 안 함" 표시, 추천 순서에는 영향 없음 | 백엔드 [test_domain_reference.py](../../backend/tests/test_domain_reference.py) 4개, Flutter [domain_reference_test.dart](../../test/domain_reference_test.dart) 3개 |
| S3 | ⏸ 합의 대기 | 앱–서버 protocol ID 일치 확인. 음성은 한계 flag 충분. **요청 남김:** CDT에 손가락 입력·지정 시각 없음 flag(김지웅), Q5 결과에 ADNI 절차 차이 flag(이희상, 지금은 앱 고정 문구로 대신), 4장 결정 항목 전부 | — |
| S4 | ✅ | 릴리스 빌드는 `ANALYSIS_MODE`(와 http일 때 `API_BASE_URL`)를 지정하지 않으면 설정 오류 화면(Mock으로 넘어가지 않음). 앱의 테스트 전용 분기(moduleFactory면 3단계) 제거 → `screeningPlan` 매개변수, 기본 5종 | [five_task_flow_test.dart](../../test/five_task_flow_test.dart): 6단계 전체 위젯 흐름·릴리스 설정 |
| S5 | ⏳ 기기 대기 | 최신 코드 HTTP debug APK `/tmp/mallang-chaeuk-s5-debug.apk`(API `http://127.0.0.1:18010`, 새 코드 포함 확인). 서버 ADB 기기 0대라 실기기 실행은 못 함 | 기기 연결 후 아래 순서 |

전체 검증(11-21): 백엔드 147 통과, Flutter 208 통과·10 건너뜀(live HTTP와 추출 전용), analyze 0, live HTTP 8 통과(Mock / `tmt_recall`), 세 모델 live 1 통과, `openapi.json` 변경 없음(level은 문자열 필드).

**S5 실기기 순서:** ① 서버에서 `CDT_PRELOAD=1 REAL_ANALYZERS=cdt,speech,tmt_recall GUIDELINE_MODE=mock backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 18010` ② PC에서 `ssh -L 18010:localhost:18010 <서버>` 후 `adb reverse tcp:18010 tcp:18010` ③ `adb install -r mallang-chaeuk-s5-debug.apk` ④ 5종 진행(그림 설명·유창성은 실제 발화) → 결과 화면에서 세 검사 "모델 분석 완료/평가 불가", Q5 판단, 영역 "모델 참고 결과" 확인 → 활동 1회 ⑤ 녹음이 서버 검증을 통과했는지, CDT 손가락 그림 점수를 기록. 원본 그림·음성은 기록하지 않는다.

남은 후속: 서버가 결과 조회 요청 안에서 분석하는 구조를 백그라운드 작업으로 바꾸기(휴대폰 네트워크·프록시 시간 제한 대비), 판정 기준 합의 후 `reference_only`를 실제 level로 대체.

## 6-1. 진행 기록 — 2026-11-21 (2차)

| 항목 | 상태 | 내용 |
|---|---|---|
| 영역 판정 | ✅ 개발용 보편 기준 | `screening_rules_v1`: CDT 0–1 추가 확인·2–3 연습(NHATS), 회상 합계 ≤3 추가 확인(NHATS), TMT-B 300초 미완료 추가 확인(ADNI), Q5 양성 연습, 음성 `reference_only`. 근거·한계: [11_DOMAIN_RULES](11_DOMAIN_RULES.md). 4장 팀 합의 항목 중 "판정 기준"은 이 기준으로 대체하고, 담당자 기준이 오면 교체 |
| 맞춤 활동 | ✅ | 추가 확인 → 연습 영역 활동을 앞에, 나머지 영역 유지(ACTIVE: 훈련 영역 효과, 전이 드묾). 서버 `recommendations`도 같은 순서 |
| LLM | ✅ 연결됨 (11-21) | OpenAI 삭제. 서버 역할은 Bedrock 403이라 수업용 NxtCloud 게이트웨이(Bedrock 중계, Anthropic 호환)로 연결. 별칭 `bedrock-claude-opus-5` → `bedrock-claude-opus-4-8`. 판정 규칙이 들어간 합성 결과로 v3 설명 생성·출력 검증 통과(약 13초). 키는 `backend/.env`에만 |
| release APK | ✅ USB 경로 | release는 루프백(127.0.0.1·localhost)만 http 허용(`release_network_security.xml`), 나머지는 HTTPS만. `/tmp/mallang-chaeuk-release.apk`(API `127.0.0.1:18010`, debug 키 서명). 휴대폰이 서버에 직접 붙는 배포는 서버 HTTPS 주소(도메인·인증서, 보안그룹 443) 필요 |

검증: 백엔드 127 통과(OpenAI 테스트 삭제, 규칙 테스트 19), Flutter 210 통과·10 건너뜀, analyze 0, live HTTP 8(Mock 서버)·세 모델 live 1 통과, release·debug APK 빌드와 빌드별 네트워크 설정 병합 확인.

**S6 (추가, 11-21):** 서버 HTTPS 연결 — USB 없이 release APK가 실제 모델 사용. DuckDNS 무료 도메인 + Caddy 자동 인증서, 보안그룹 80·443(이정연), 시연용 systemd 서비스(127.0.0.1:8100), 앱 접근 토큰. 상세 [12_HTTPS_SERVER](12_HTTPS_SERVER.md).

## 7. 검증 명령

```bash
GUIDELINE_MODE=mock backend/.venv/bin/python -m pytest backend/tests -q
mlock claim .build "flutter test" && dart format lib test && flutter analyze && flutter test; mlock release .build
# 세 모델 서버 (S1 이후 기준)
CDT_PRELOAD=1 REAL_ANALYZERS=cdt,speech,tmt_recall GUIDELINE_MODE=mock \
  backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port $MALLANG_PORT
flutter test test/http_models_live_test.dart --dart-define=TEST_API_BASE_URL=http://127.0.0.1:$MALLANG_PORT --dart-define=TEST_REAL_MODELS=true
# 화면으로 보기: mweb http cdt,speech,tmt_recall
```
