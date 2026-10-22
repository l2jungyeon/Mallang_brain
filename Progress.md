# 말랑뇌 만들기 — 개발 진행 현황

사용자 키 없는 경로 확인 · 2026-10-16: 사용자 터미널에서도 GET models/POST responses는 JSON 401이며 프록시·인증서 환경변수는 미설정이다. 가이드라인 호출의 400/non_json 원인은 여전히 미확인이다. backend/check_guideline.py에 --auth-only 읽기 전용 인증 조회와 키 형태 확인을 추가하고 README에 설명했다. 키/목록/원문을 출력하지 않으며 실제 생성 성공으로 기록하지 않는다.

위 네트워크 진단 변경의 검증: 서버 전체 pytest 66개 통과(기존 deprecation 경고 1개). Flutter/Android 코드는 변경하지 않아 이번 Flutter 검증/APK는 미실행이며 사용자 터미널의 --network-only 결과는 확인 대기다.

LLM non_json 경로 확인 · 2026-10-16: 사용자 진단은 HTTP 400/non_json이다. 원문을 보지 않아 응답 생성 주체나 원인은 미확인이다. 에이전트에서 키 없는 GET models/POST responses는 모두 JSON 401을 반환했다(제한된 실행에서는 ConnectError, 승인된 네트워크 실행에서 확인). 사용자 터미널과 동일한 환경으로 간주하지 않는다. backend/check_guideline.py에 --network-only 옵션과 비밀정보 비노출 테스트, backend/README.md 절차를 추가했다. 실제 키/유료 생성은 실행하지 않았다.

LLM other/other 진단 보완 · 2026-10-16: 사용자 HTTP 400의 code/param이 모두 허용 목록 밖이라 원인은 여전히 미확인이다. 서버는 원문을 출력하지 않고 오류 메시지의 고정 패턴/응답 형태를 reason 힌트로 분류한다. backend/check_guideline.py로 앱 검사 없이 미평가 합성 상태 한 번을 실제 제공업체에 요청할 수 있게 했다(명시적으로 실행할 때만 외부 호출/비용 발생). backend/README.md에 절차를 추가했다. backend/.env.example의 키 값을 비웠으며 노출된 키는 폐기 대상이다. 서버 전체 pytest 64개 통과, 기존 Starlette/httpx deprecation 경고 1개. 실제 유료 호출/사용자 확인은 실행하지 않았고 복구 완료로 기록하지 않는다. Flutter/Android 변경이 없어 이번에 Flutter 검사/APK는 재실행하지 않았다.

LLM HTTP 400 추가 진단 · 2026-10-16: 사용자가 LLM_REQUEST_ERROR를 확인했다. 구체적인 거절 항목은 미확인이며 복구 완료로 기록하지 않는다. backend/app/guidelines.py에 허용 목록 기반 code/param 경고 한 줄을 추가했다. 임의 문자열·원문·키 비노출을 포함해 backend/tests/test_guidelines.py 29개 통과(기존 deprecation 경고 1개). backend/README.md에 재시작/진단 절차를 반영했다. Flutter/Android 변경이 없어 format/analyze/Flutter 테스트·APK는 이번에 재실행하지 않았다. 실제 제공업체 재호출과 사용자 수동 확인은 미실행이다.

LLM 실패 화면 진단 보완 · 2026-10-16: 사용자 제보 당시 8000번 health의 guideline_mode=openai를 읽기 전용으로 확인했다. 개별 실패 원인은 아직 오류 코드 확인 대기이며 실제 생성 성공으로 기록하지 않는다. 앱에 허용된 오류 코드/원인 안내를 추가하고 서버의 429 잔액·한도와 일시 제한, 401 인증/403 권한/404 모델/400 요청 오류를 구분했다. 원본 응답·키는 노출하지 않는다. 변경은 backend/app/guidelines.py, lib/app/app.dart·copy.dart, 관련 테스트와 backend README다. format/analyze 통과, 서버 LLM 관련 25개·앱 관련 13개 통과, 추가 원문 비노출 테스트도 확인했다. 전체 테스트/APK·추가 유료 OpenAI 호출은 이번 진단에서 실행하지 않았다. 서버의 새 분류는 사용자 서버 재시작 후 적용되며 현재 결과의 코드 표시는 Flutter Hot Reload로 확인할 수 있다.

문서 동기화 · 2026-10-16: 프롬프트 파일 밖 채팅에서 확정한 5개 준비 단계 흐름, 개발 시나리오 UI 제거, 결과·가이드라인 통합, 연속 활동, Mock 기반 OpenAI 설명을 코드와 대조했다. README·요구사항·설계/API·로드맵·검증·후속 프롬프트의 오래된 현재형 설명을 정리했다. CDT 미리보기 제거는 코드에 반영되지 않아 완료로 기록하지 않았다. 이번 작업은 문서만 수정했으며 아래 앱/서버 테스트 결과는 이전 구현 작업의 실제 실행 기록이다.

## 최신: Mock 결과 기반 OpenAI 가이드라인 연결

- 서버 GuidelineService/OpenAIGuidelineProvider를 추가했다. GUIDELINE_MODE=openai와 서버 OPENAI_API_KEY/OPENAI_MODEL을 설정하면 Responses API의 strict JSON Schema로 Mock 검사/영역 상태를 설명한다. raw 음성·그림·전사·세션 ID·사용자 정보는 전송하지 않는다. 스크리닝 분석은 계속 Mock이다.
- terminal 결과를 먼저 표시하고 guideline pending만 독립 조회한다. 출처 llm/openai와 입력 mock·result revision·prompt/schema/model 참조를 검증한다. 생성 실패 시 검사 결과와 프로그램 시작을 유지하고 가이드라인만 재시도한다. job당 최초 포함 최대 3회, Idempotency-Key·취소/삭제/늦은 응답을 처리한다. 기본 mock 모드는 외부 호출이 없다.
- 변경: backend/app/guidelines.py·main.py·models.py, backend/.env.example·openapi.json·README, Flutter module/interface·parser·controller·통합 가이드라인 표시, backend/tests/test_guidelines.py·test_api.py와 test/guideline_test.dart, 설정/계약/검증 문서. 기존 httpx를 재사용하고 새 SDK/Android 의존성은 추가하지 않았다.
- 검증: format 40개 파일, analyze No issues found. 서버 pytest 40개 통과(기존 Starlette/httpx deprecation 경고 1개), 기본 Flutter 75개 통과·live HTTP 6개 건너뜀, 로컬 HTTP 포함 실행 81개 전부 통과. OpenAPI snapshot 일치·합성 OpenAI 요청/성공·인증/제한/거절/불완전/금지 표현/미평가 검증·중복/재시도/취소·결과 유지·이전 세션의 늦은 응답 포함.
- 실제 OpenAI 키/모델은 현재 환경에 없어 유료 호출은 미실행이다. 합성 응답 검증과 실제 생성 검증을 구분한다. 사용자 emulator/실기기 확인·이번 APK 빌드는 미실행이다. 실행은 backend/README.md를 따른다. 아래 이전 이력보다 이 절의 상태를 우선한다.

## 최신: 결과·가이드라인 통합과 연속 인지 건강 활동

- 검사 결과 아래 가이드라인/실패 안내를 직접 표시한다. 홈과 결과의 프로그램 버튼은 세부 영역별 목록 대신 하나의 회차 안내→시작!→13개 활동→완료로 이어진다.
- cognitive_quizzes_7_domains의 자체 한국어 demo를 참고해 7유형의 활동을 연결했다. 원본 영어 문항 전체나 검사 소스를 번들에 넣지 않았으며 기억 제시·반응 대기는 자체 demo 변형이다. 출처/버전·차이는 docs/06_MODULE_INTEGRATION.md를 따른다.
- 승인 추천의 ID/영역과 evaluated/demo 활동 안내를 참고해 순서만 조정한다. Mock 기반 데모 추천이며 실제 인지 능력의 임상 개인화나 난이도 판정이 아니다. 미평가·screening 점수는 유지한다.
- 변경: lib/app/app.dart, lib/features/programs/program_content.dart·program_journey.dart·program_journey_screen.dart, test/program_journey_test.dart·widget_test.dart와 README/설계/로드맵/연결/검증/일정·6단계 프롬프트.
- 검증: dart format 39개 파일 확인/추가 변경 없음, flutter analyze No issues found, flutter test 71개 통과·live HTTP 6개 건너뜀. 추천 순서·7유형 완료·중복/오래된 응답·새 회차·기억/반응 시간·로딩 실패/재시도·뒤로가기·background·큰 글씨 포함. 서버·Android/build 설정은 변경하지 않았고 HTTP live/서버 테스트·APK 빌드는 이번에 재실행하지 않았다.
- 사용자 emulator/실기기 수동 확인은 미확인이다. 최신 소스로 완전 재실행 후 검사 결과와 가이드라인이 함께 보이는지, 시작! 후 활동이 이어지는지 확인한다. 실제 모델/LLM·TMT-B/지연 회상 수집·기록 영구 저장은 후속이다.

이하 내용은 해당 작업 당시의 이력이다. 최신 상태와 검증은 위 기록을 우선한다.

최근 오류 수정: 5개 runtime plan의 phase 검증 실패와 HTTP 분석기의 3개 입력 계약 불일치를 수정했다. 준비 화면을 명시적으로 허용하고 실제 입력 3종만 전달하며 결과에는 TMT-B·회상 미평가를 합쳐 5종/partial로 표시한다. 실제 TMT-B·회상 수집과 프로그램 실행은 미구현이다. 최신 소스로 재실행한 사용자 수동 확인은 대기 중이다.

오류 수정 검증: dart format 성공, flutter analyze No issues found, 로컬 FastAPI를 실행한 flutter test --dart-define=TEST_API_BASE_URL=http://127.0.0.1:8765에서 70개 전부 통과했다. 5개 controller→HTTP 결과·파일 정리와 로컬 Mock·통신 실패 보존을 포함한다. Android/build 설정은 이번 수정에서 변경하지 않았고 APK 빌드는 재실행하지 않았다.

문서·코드/앱 자동 검증: 2026-10-16

현재 **1·2·2.5·3단계를 유지하며 4단계 FastAPI Mock HTTP 연결을 구현**했다. 최신 자동 검증과 APK는 아래 4단계 기록을 따른다. 실제 마이크·기기 사용자 수동 확인은 대기 중이며 분석은 계속 Mock이다.

[개발 문서 읽는 순서](README.md) · [단계별 요청 선택](prompts/02_NEXT_STEPS.md) · [최신 수동 체크리스트](docs/05_DECISIONS_AND_CHECKS.md). 다음 새 개발은 [5단계 모델·가이드라인](prompts/05_MODEL_ADAPTERS.md)으로 제공 자료를 먼저 확인하며 완료된 입력의 회귀 검증은 [00번 요청](prompts/00_REVIEW_AND_VERIFY.md)을 사용한다.

스크리닝·퀴즈 데이터셋 프로그램·LLM의 확장성 점검과 후속 연결 방식은 [모듈 연결 설계](docs/06_MODULE_INTEGRATION.md)를 참고한다. 구현 상태는 변하지 않았으며 프로그램 실행·실제 모델·LLM은 여전히 미구현이다.

이후 제공된 [cognitive_quizzes_7_domains](cognitive_quizzes_7_domains/README_ko.md)의 실제 문항/과제 소스와 한국어 browser demo를 확인해 연결 설계를 구체화했다. 자료는 있지만 Flutter 프로그램 실행은 아직 미구현이다. 6단계 첫 대상은 demo의 2×2 모양 회전 2문항이다.

## 현재 단계별 상태 · 채팅 변경 반영

| 단계 | 범위 | 구현·자동 검증 | 사용자 수동 확인 |
|---|---|---|---|
| 1단계 | 한국어 홈, 검사 안내, Mock 분석, 결과·가이드라인·프로그램 목록 | 완료 | 미확인 |
| 2단계 | CDT 그리기, stroke·시간 기록, PNG export·미리보기 | 완료 | 미확인 |
| 2.5단계 | 가변 검사 계획·실행 단계·capability·지연 회상 시간 구조 | 완료·자동 검증 | 미확인 |
| 3단계 | 그림 설명·SFT 실제 녹음·재생·파일 검증·제출 | 완료 | 미확인 |
| 4단계 | FastAPI Mock 서버·HTTP 연결 | 완료·자동 검증 | 미확인 |
| 5단계 | 실제 모델·LLM 어댑터 | Mock 기반 OpenAI 설명 구현·합성 검증, 실제 선별 모델 미구현 | 실제 OpenAI 호출·기기 확인 미확인 |
| 6단계 | 통합 결과→연속 인지 건강 프로그램 | 7유형/13개 데모 활동 실행·자동 검증 완료 | 미확인 |
| 7단계 | TMT-B·지연 회상 실제 입력 | 준비 화면만 구현, 실제 수집/분석 미구현 | 실제 입력 미실행 |

## 현재 화면 흐름

```text
한국어 홈 → 선별검사 안내
→ 학습 준비 (placeholder)
→ CDT 실제 그리기·그림 제출
→ 자체 그림 설명 녹음·확인·제출 → SFT 데모 범주·타이머·녹음·확인·제출
→ TMT-B 준비 → 회상 준비 (placeholder)
→ 로컬/HTTP Mock 분석 → 검사 결과·가이드라인 한 화면
→ 프로그램 시작! → 조합된 13개 연속 활동 → 완료
```

CDT 제출 이후에는 **수집한 그림 확인**에서 PNG를 볼 수 있다. 음성 두 검사는 **녹음 시작→녹음 정지→녹음 확인→녹음 제출**로 진행한다. 시간 종료로 정지해도 제출 전에는 완료되지 않는다.

2.5단계에서 5개 검사 구조와 학습/회상 실행 단계를 분리했다. 현재 앱 진입점은 명시적인 placeholder 허용 runtime을 사용해 5개 검사/6개 단계를 보여준다. 기본 3종 계획과 차단된 구조 검증 계획도 남아 있다. 실제 수집 3종만 분석기에 전달하고 TMT-B/회상은 미평가로 합친다. 5개 흐름은 연결됐지만 **5개 실제 입력/분석 가능** 상태는 아니다.

## 구현된 기능

### 1단계 — Mock 앱 흐름

- ChangeNotifier와 기본 Navigator 기반 세션·검사 순서 관리.
- 새 검사 시작 시 초기화, 중복 완료·제출 방지, 검사 중단·뒤로가기·배경 전환 처리.
- `ScreeningModule.submit/getStatus/cancel`을 통한 교체 가능한 분석 경계.
- 결정적인 정상·부분 결과·오류 fixture. 오류 시나리오는 첫 조회 실패 후 같은 분석 ID로 재시도하면 정상 fixture를 반환하며, 부분 시나리오는 재조회해도 부분 결과를 유지한다.
- 가이드라인 실패와 검사 결과를 구분하고 취소·이전 세션의 늦은 응답을 무시한다.
- 결과에 **데모 결과 · 실제 분석 아님** 표시. 일화 기억(지연 회상)·처리속도·주의는 **미평가**로 표시하며 임의 점수나 신뢰도를 만들지 않는다.

### 2단계 — CDT 실제 입력

- pointer down/move/up/cancel을 stroke 단위로 기록하고 좌표를 0~1로 정규화한다.
- attempt 시작 기준 monotonic elapsed_ms, 전체 duration_ms, canvas·export 크기를 보존한다.
- 논리 canvas 320×320을 화면에 맞춰 표시하며, 동일한 stroke 렌더러로 640×640 PNG를 만든다.
- PNG와 불변 stroke JSON을 같은 attempt ID로 묶어 세션 메모리에 보관한다.
- 빈 입력·미완료 획 제출을 차단한다. 취소 획은 원본 기록에 남기고 완성 그림에서는 제외한다.
- 다시 그리기는 새 attempt·clock으로 시작하며 기존 시도는 interrupted 기록으로 남긴다.
- export 실패 시 그림을 유지하고 재제출을 허용한다. 중복 제출·이탈·dispose 이후 늦은 export 결과를 처리한다.
- 실제 그림 입력과 데모 분석을 UI에서 구분하고, 제출한 PNG 미리보기를 제공한다.
- `demo_cdt_v1` 자유 시계 그리기 설정을 사용한다. 지정 시각·임상 채점 기준은 확정하지 않았다.

## 코드와 문서 위치

| 역할 | 파일·경로 |
|---|---|
| 앱 진입점·화면·UI 문구 | [lib/main.dart](lib/main.dart), [lib/app/app.dart](lib/app/app.dart), [lib/app/copy.dart](lib/app/copy.dart) |
| 세션·분석 계약 | [models.dart](lib/features/screening/domain/models.dart), [screening_module.dart](lib/features/screening/domain/screening_module.dart), [screening_controller.dart](lib/features/screening/presentation/screening_controller.dart) |
| CDT 입력·수집 | [cdt_input.dart](lib/features/screening/domain/cdt_input.dart), [cdt_drawing_controller.dart](lib/features/screening/presentation/cdt_drawing_controller.dart) |
| CDT 렌더링·PNG·화면 | [cdt_png_exporter.dart](lib/features/screening/data/cdt_png_exporter.dart), [cdt_input_view.dart](lib/features/screening/presentation/cdt_input_view.dart) |
| 음성 계약·플랫폼·파일 검증 | [audio_input.dart](lib/features/screening/domain/audio_input.dart), [audio_ports.dart](lib/features/screening/domain/audio_ports.dart), [platform_audio.dart](lib/features/screening/data/platform_audio.dart), [wav_validator.dart](lib/features/screening/data/wav_validator.dart) |
| 음성 수집·재생·화면 | [audio_capture_controller.dart](lib/features/screening/presentation/audio_capture_controller.dart), [audio_input_view.dart](lib/features/screening/presentation/audio_input_view.dart) |
| Mock 분석·활동 데이터 | [mock_screening_module.dart](lib/features/screening/data/mock_screening_module.dart), [program_repository.dart](lib/features/programs/program_repository.dart), [assets/mock/](assets/mock/) |
| 테스트 | [cdt_test.dart](test/cdt_test.dart), [cdt_test_support.dart](test/cdt_test_support.dart), [screening_test.dart](test/screening_test.dart), [widget_test.dart](test/widget_test.dart) |
| 요구사항·설계·검증 기록 | [docs/](docs/), [README.md](README.md), [AGENTS.md](AGENTS.md) |

현재 codex_devkit/는 없다. 원본이 제공되더라도 실제 상태는 루트 문서와 코드로 확인한다.

## 검증 결과

아래 표는 2단계 구현 당시 결과다. 2.5·3단계 결과는 아래 별도 기록을 따른다.

| 검증 | 결과 |
|---|---|
| SDK 확인 | Flutter 3.47.5 / Dart 3.13.4 |
| `dart format lib test` | 성공 — 기존 SDK의 dart.exe 직접 실행 |
| `flutter analyze` | No issues found |
| `flutter test` | 22개 테스트 전부 통과 |
| `flutter build apk --debug` | 성공 |
| PNG 검증 | 실제 디코딩, 크기·픽셀 위치·흰 배경·취소 획 제외·한 점 입력 확인 |
| 화면 자동 검증 | 기존 흐름, 큰 글씨, 캔버스 리빌드 유지, 그리기 중 스크롤 방지, redraw·export 오류·PNG 미리보기 확인 |
| 에뮬레이터·실기기 수동 검증 | 미확인 — 마지막 기기 조회에 Android 연결 없음 |

빌드 산출물은 `build/app/outputs/flutter-apk/app-debug.apk`다. Android SDK XML 형식 버전 경고가 있었으나 빌드는 성공했으며 환경을 재설치하지 않았다.

## PNG와 에뮬레이터 확인

앱에서는 그림 제출 후 **수집한 그림 확인**을 열어 실제 입력과 PNG를 비교한다. 사용자 그림은 영구 파일로 저장하지 않는다.

자동 테스트의 합성 PNG·JSON은 다음 명령으로 생성할 수 있다.

```powershell
flutter test test/cdt_test.dart
```

- [합성 PNG](build/cdt_preview/synthetic.png): 흰 배경의 검은 가로선 하나. 취소된 획은 포함되지 않는다.
- [합성 stroke JSON](build/cdt_preview/synthetic.strokes.json): attempt ID, 크기, 시간, 정규화 좌표와 획 상태를 확인할 수 있다.
- 두 파일은 합성 테스트 데이터이며 실제 사용자 입력이 아니다. `build/`는 Git 추적 대상에서 제외된다.

에뮬레이터는 기존 AVD를 실행한 뒤 `flutter devices`에 표시된 Android ID를 사용한다.

```powershell
flutter emulators --launch Pixel_8_API_35
flutter devices
# 아래 ANDROID_DEVICE_ID를 실제 기기 ID로 바꾼다.
flutter run -d ANDROID_DEVICE_ID
```

아래는 2단계 당시 수동 항목이다. 현재 코드는 3단계 실제 음성을 포함하므로 최신 수동 순서는 검증 문서의 3단계 항목을 사용한다. 확인 상태는 모두 미확인이다.

1. 빈 그림 제출 차단, 여러 획·점 그리기, canvas 밖 스크롤을 확인한다.
2. 회전·글자 크기 변경 후 그림 유지와 버튼 접근을 확인한다.
3. 다시 그리기 후 초기화, 제출 연속 탭 방지, PNG 미리보기와 원본 그림 일치를 확인한다.
4. 뒤로가기의 계속/중단, 배경 전환 후 중단 안내, 새 세션 초기화를 확인한다.
5. 그림 설명·SFT의 데모 진행, 결과 배너·미평가 영역, partial/error 재시도를 확인한다.

상세 순서는 [검증 체크리스트의 2단계 항목](docs/05_DECISIONS_AND_CHECKS.md)을 따른다.

## 2.5단계 검증 기록 — 2026-10-09

이 절은 당시 기록이며 아래 placeholder/데모 완료 순서는 현재 실제 음성 입력에 적용하지 않는다.

- `dart format lib test`: 성공 (19개 Dart 파일).
- `flutter analyze`: No issues found.
- `flutter test`: 31개 전부 통과. 기본 흐름/CDT 회귀, 가변 순서·개수·진행률, 5개 검사/6단계와 입력 묶음, capability 차단, 학습 선행 조건·fake clock, 초기화·중단·늦은 응답, 결과 확장·누락 표시 포함.
- Flutter 3.47.5 / Dart 3.13.4, 기존 ChangeNotifier/Navigator 유지. 신규 의존성 없음.
- debug APK: 이번 미실행 — Android/build 설정 변경 없음. 기존 APK는 2단계 산출물이다.
- 사용자 수동 확인: 미확인. 아래 순서로 기본 3개 흐름을 확인한다. 확장 계획 선택 메뉴는 없으며 5개 수행은 아직 불가하다.

1. 홈→안내→CDT의 1/3 표시, 빈 입력 차단과 다시 그리기를 확인한다.
2. 그림 제출 후 2/3 그림 설명, 3/3 SFT 순서와 데모 완료를 확인한다.
3. 수집한 그림 확인에서 PNG와 실제 그림을 비교한다.
4. 결과→가이드라인→프로그램 목록에서 데모 배너와 지연 회상·속도·주의 미평가를 확인한다.
5. partial/error 재시도, 중단·뒤로가기·배경 전환과 새 세션 초기화를 확인한다.

변경 파일과 설계 상세: [검사 확장 구조](docs/02_ARCHITECTURE.md), [로컬 계약](docs/03_API_CONTRACT.md), [로드맵](docs/04_ROADMAP.md), [2.5 재현 프롬프트](prompts/02_5_EXTENSIBILITY.md).

## 3단계 검증·제약 — 2026-10-09

- Flutter 3.47.5 / Dart 3.13.4, ChangeNotifier/Navigator 유지. record 7.1.1, permission_handler 13.0.2, path_provider 2.1.6, audioplayers 6.8.1 추가.
- format 성공, analyze 오류 없음, flutter test 54개 통과. 권한·lifecycle·시간 종료·늦은 응답·재녹음·파일 검증·소유권, CDT와 전체 UI 흐름 회귀 포함.
- debug APK 성공: build/app/outputs/flutter-apk/app-debug.apk. 첫 compileSdk 36 빌드 실패를 설치된 SDK 37 설정으로 해결했다. Gradle이 CMake 3.22.1을 자동 설치했다. 새 의존성 반영 후에는 hot reload 대신 앱을 완전히 재시작한다.
- PD 자체 공원 장면/수동 정지/최대 120초, SFT 동물 범주/30초는 개발용 demo protocol이다. 임상 기준이 아니다.
- 오디오는 제출 전 collector 소유, 제출 후 세션 소유이며 다음 화면에서도 유지한다. 재녹음·취소·새 세션·dispose에서 소유 파일을 정리한다. 강제 종료 잔여 파일은 다음 오디오 파일 초기화 때 정리하며 즉시 삭제를 보장하지 않는다.
- 요청값/recorder 보고값/파일 header 확인값을 분리한다. 보고되지 않은 값은 null이며 WAV 재생 duration과 monotonic 수행 시간은 별도다. 로컬 검증은 파일 구조 기준으로 무음/발화 내용 품질을 판정하지 않는다.
- 실제 마이크/스피커 수동 확인: 미확인. Android emulator-5554와 SM A256N 연결은 조회했다. 자세한 확인 순서는 docs/05_DECISIONS_AND_CHECKS.md의 3단계 항목을 따른다.
- 5개 구조 준비는 완료지만 TMT-B/회상 실제 수행은 아직 불가다. 서버 수용 형식 협의/업로드/전사/모델/한국어 검증은 미구현이며 다음 개발 단계는 4단계 API 연결이다.

## 3단계 당시 남은 제약과 다음 작업 — 과거 기록

음성 녹음·재생·타이머는 구현했고 실제 기기 확인이 남았다. 서버/API·AI 모델·LLM·로그인·DB·확장 검사·프로그램 게임은 아직 없다. 세션은 복원하지 않으며 음성은 임시 파일 기반이다. 앱은 치매·MCI 확진 도구가 아니다.

다음 개발 범위는 **4단계 FastAPI Mock HTTP 연결**이다. 실제 서버/OpenAPI 존재와 음성 수용 형식을 먼저 확인하고 현재 입력/분석 경계를 유지한다. 분석 모델은 아직 Mock이다.

단계별 완료 조건과 이력은 [로드맵](docs/04_ROADMAP.md)을 기준으로 갱신한다.

## 문서·프롬프트 정리 — 2026-10-14

루트 코드·테스트 목록·pubspec/lock·Android 설정·SDK를 대조했다. Flutter 3.47.5/Dart 3.13.4, 3개 실제 입력과 Mock 분석, 확장 capability 차단을 확인했다. README의 제안 폴더/옛 APK 설명과 중복 프롬프트를 정리하고 2·4~7단계, 현황 검증·오류 수정 요청을 전용 파일로 분리했다. 요구사항/설계/API/검증 문서에서 현재 구현과 후속 제안·과거 기록을 구분했다.

이번 변경은 Markdown뿐이다. 문서 19개의 코드 블록 구분, 로컬 링크 85개(재생성 가능한 build 산출물 제외), 전용 text 요청 블록 10개와 git diff --check를 검증해 통과했다. 작업 중 Q&A.md가 삭제된 상태를 확인해 복원하지 않고 README 참조를 제거했다. 앱 format/analyze/test/APK는 재실행하지 않았다. 과거 54개 테스트·APK 기록과 사용자 수동 미확인 상태는 유지한다. 문서 정리는 새 기능 구현 완료가 아니다.

## 세 모듈 확장성 점검·연결 설계 — 2026-10-15

실제 Plan/Execution/capability, ScreeningModule/controller, 결과 파서·fixture, ProgramRepository/목록, GuidelineScreen과 테스트를 대조했다. 검사 순회·분석 주입 기반은 준비돼 있으나 실제 모드와 provenance/버전·추천 보존, typed 프로그램/가이드라인과 주입·실행/독립 조회는 보완이 필요하다. docs/06_MODULE_INTEGRATION.md에 코드 근거·흐름도·데이터셋 변환/검수·서버 LLM·실패/상태 계약·단계별 연결을 정리하고 관련 안내/프롬프트에 반영했다.

이번 변경은 문서뿐이며 서버/모델/LLM 호출·퀴즈 실행·앱 format/analyze/test/APK와 기기 수동 확인은 수행하지 않았다. 마지막 54개 테스트·APK 기록은 2026-10-09 그대로다. 연결 설계 작성은 모듈 연결 완료가 아니다.

문서 검증: Markdown 20개의 코드 블록, 로컬 링크 105개(재생성 가능한 build 산출물 제외), 전용 요청 블록 10개와 git diff --check를 확인해 통과했다. 기존 변경 사항과 Q&A.md 삭제 상태는 유지했다.

## 제공 퀴즈 폴더 기반 연결 문서 갱신 — 2026-10-15

cognitive_quizzes_7_domains의 index·reader·원문·한국어 demo·품질/출처/manifest를 확인했다. 실제 20 JSONL/9,672 Analogy 행과 22 Trivia 원문/49,716행, 19 원본 과제·7개 demo 유형/13 trial을 확인했다. 정답/encoding/중복·가변 보기 검사와 541파일 SHA-256 대조는 read-only로 수행했으며 저장된 품질 보고서와 일치했다. 원본/보고서를 변경하거나 런타임을 설치하지 않았다.

06 연결 설계에 실제 schema/영역 alias·adapter/renderer·출처/버전·품질 처리와 첫 matrix_rotation 프로그램을 반영하고 README·요구사항·설계/API·로드맵·검증·6단계 요청을 맞췄다. 원문 자료가 없다는 이전 전제는 폴더 제공 후 갱신했다. 이번은 문서 작업이며 변환기/Flutter 프로그램/서버·LLM은 구현하지 않았다. 앱 format/analyze/test/APK와 browser/emulator/PEBL/jsPsych 실행은 미실행이고 사용자 수동 확인은 미확인이다.

문서 20개, 로컬 링크 123개(재생성 가능한 build 산출물 제외), 전용 요청 블록 10개의 구조/공백 검사와 git diff --check를 확인해 통과했다. 데이터 폴더의 원문·manifest·품질 보고서는 그대로 보존했다.

## 4단계 — FastAPI Mock HTTP 연결 · 2026-10-16

- backend/app의 동의·session/attempt·multipart·analysis/status/cancel·프로그램 목록/상세·session 삭제와 메모리 idempotency를 구현했다. 서버는 단일 프로세스·32세션/10분 TTL의 로컬 개발용이고 원본은 검증 후 보관하지 않는다. DB/실제 모델/LLM/게임 실행은 없다.
- AppConfig(mock/http와 origin URL), 기존 Dio를 쓴 ApiClient/ApiScreeningModule, ID/asset 매핑·동일 키 timeout 재전송·취소/파일 lease·typed 프로그램 주입과 추천/모델/매핑 버전 보존을 추가했다. HTTP 응답도 analysis_mode=mock이며 로컬 Mock fallback은 없다.
- Android INTERNET 권한과 debug 전용 local host HTTP 예외를 추가했다. release cleartext는 금지한다. 기존 SDK/Flutter/프로젝트를 재생성하지 않았고 backend 전용 venv와 잠금 의존성만 추가했다.
- 실행/검증 명령은 [backend README](backend/README.md), 다음 일정은 [07 문서](docs/07_DEVELOPMENT_SCHEDULE.md), 실제 계약은 [API/OpenAPI](docs/03_API_CONTRACT.md)를 따른다. 서버 재시작 시 ID/키가 사라지므로 기존 job 복원을 가정하지 않는다.
- API 35 기존 AVD에서 10.0.2.2:8765 health HTTP 200을 자동 확인했다. headless/no-audio 통신 검사이며 사용자 앱 화면·실제 마이크·스피커·실기기 수동 확인은 미확인이다.
- 검증 중 테스트 서버 재시작으로 live 연결이 일시 실패했으나 최신 서버를 고정해 재실행했다. 최종 검증 결과는 아래 확정 기록을 따른다. 모델/퀴즈 단계와 임상 검증은 이번 범위 밖이다.

### 최종 검증 확정

- dart format lib test: 33개 파일 확인, 추가 변경 없음. flutter analyze: No issues found.
- flutter test 기본 실행: 62개 통과, 로컬 서버 URL이 필요한 6개 건너뜀.
- flutter test --dart-define=TEST_API_BASE_URL=http://127.0.0.1:8765: 68개 모두 통과. 실제 controller의 세션 시각/수집·파일 삭제, 합성 PNG/stroke/WAV HTTP 전송과 정상/부분/오류/실패/guideline 실패 포함.
- backend pytest: 23개 통과. OpenAPI snapshot·동의·자산 일치/형식·동시 idempotency·응답 유실 재전송·cancel/TTL·program 조회 포함. 잠금 Starlette/httpx deprecation 경고 1개.
- debug APK: 기본 및 HTTP 설정 빌드 성공. 최신 산출물 build/app/outputs/flutter-apk/app-debug.apk는 ANALYSIS_MODE=http, API_BASE_URL=http://10.0.2.2:8000 설정이다. Android SDK XML/native-access 경고는 기존 환경 경고이며 빌드는 성공했다.
- 기존 API 35 AVD headless/no-audio에서 10.0.2.2:8765/api/v1/health의 HTTP 200/analysis_mode=mock 확인. 앱 설치/화면 조작·실제 녹음/재생·실기기 확인은 미확인이다. 테스트용 서버/AVD는 확인 후 종료한다.
- 사용자 확인 순서: 서버 실행 → HTTP 앱 완전 재시작 → 동의/실제 입력·결과/재시도·중단 → 프로그램 목록/상세. 세부 명령과 제한은 backend/README.md와 docs/05_DECISIONS_AND_CHECKS.md에 있다.
