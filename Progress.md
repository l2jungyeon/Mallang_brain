# 말랑뇌 만들기 — 개발 진행 현황

문서·코드 대조: 2026-10-15 / 마지막 앱 자동 검증 기록: 2026-10-09

현재 **1·2·2.5단계에 이어 3단계 실제 음성 녹음·재생 입력을 구현**했다. 최신 자동 검증과 APK 결과는 아래 3단계 기록을 따른다. 실제 마이크·기기 수동 확인은 대기 중이며 분석은 결정적인 Mock이다.

[개발 문서 읽는 순서](README.md) · [단계별 요청 선택](prompts/02_NEXT_STEPS.md) · [최신 수동 체크리스트](docs/05_DECISIONS_AND_CHECKS.md). 현재 새 개발 요청은 [4단계 HTTP 연결](prompts/04_MOCK_HTTP.md)이며 완료된 입력의 회귀 검증은 [00번 요청](prompts/00_REVIEW_AND_VERIFY.md)을 사용한다.

스크리닝·퀴즈 데이터셋 프로그램·LLM의 확장성 점검과 후속 연결 방식은 [모듈 연결 설계](docs/06_MODULE_INTEGRATION.md)를 참고한다. 구현 상태는 변하지 않았으며 프로그램 실행·실제 모델·LLM은 여전히 미구현이다.

이후 제공된 [cognitive_quizzes_7_domains](cognitive_quizzes_7_domains/README_ko.md)의 실제 문항/과제 소스와 한국어 browser demo를 확인해 연결 설계를 구체화했다. 자료는 있지만 Flutter 프로그램 실행은 아직 미구현이다. 6단계 첫 대상은 demo의 2×2 모양 회전 2문항이다.

## 단계별 상태

| 단계 | 범위 | 구현·자동 검증 | 사용자 수동 확인 |
|---|---|---|---|
| 1단계 | 한국어 홈, 검사 안내, Mock 분석, 결과·가이드라인·프로그램 목록 | 완료 | 미확인 |
| 2단계 | CDT 그리기, stroke·시간 기록, PNG export·미리보기 | 완료 | 미확인 |
| 2.5단계 | 가변 검사 계획·실행 단계·capability·지연 회상 시간 구조 | 완료·자동 검증 | 미확인 |
| 3단계 | 그림 설명·SFT 실제 녹음·재생·파일 검증·제출 | 완료 | 미확인 |
| 4단계 | FastAPI Mock 서버·HTTP 연결 | 미구현 | 미실행 |
| 5단계 | 실제 모델·LLM 어댑터 | 미구현 | 미실행 |
| 6단계 | 인지 프로그램 1종 실행 | 미구현 — 목록만 제공 | 미실행 |
| 7단계 | TMT-B·지연 회상 확장 | 미구현 | 미실행 |

## 현재 화면 흐름

```text
한국어 홈 → 선별검사 안내
→ CDT 실제 그리기·그림 제출
→ 자체 그림 설명 녹음·확인·제출 → SFT 데모 범주·타이머·녹음·확인·제출
→ Mock 분석 대기 → 검사별 상태·영역별 결과
→ 가이드라인 → 인지 프로그램 목록
```

CDT 제출 이후에는 **수집한 그림 확인**에서 PNG를 볼 수 있다. 음성 두 검사는 **녹음 시작→녹음 정지→녹음 확인→녹음 제출**로 진행한다. 시간 종료로 정지해도 제출 전에는 완료되지 않는다.

2.5단계에서 5개 검사 구조(`clock_drawing`, `picture_description`, `semantic_fluency`, `trail_making_b`, `delayed_recall`)와 학습·회상 실행 단계를 표현할 수 있게 했다. 기본 3개 계획은 계속 실행 가능하지만, TMT-B·지연 회상 capability가 없는 5개 계획은 일반 사용자 실행을 차단한다. 따라서 **5개 검사 구조 준비**는 완료했지만 **5개 검사 실제 수행 가능** 상태는 아니다.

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

## 남은 제약과 다음 작업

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
