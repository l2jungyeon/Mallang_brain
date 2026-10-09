# 05. 확정 사항·질문·검증 체크리스트

## 2.5단계 결정·검증 — 2026-10-09

검사 종류와 실행 단계는 분리한다. 5개 검사 구조는 6개 단계로 표현하며 학습·회상은 하나의 task attempt/input/result다. 구조용 demo 순서는 임상 protocol이 아니다. 입력·Mock 분석 capability가 없는 TMT-B/지연 회상 계획은 시작/재시도/Mock 제출을 차단한다. 개발 구조 실행기는 실제 수행이나 입력 수집 기능을 제공하지 않는다.

시간은 세션 시작 원점을 가진 주입 가능한 monotonic clock으로 측정한다. 목표와 허용 범위는 기본 null이고, 목표만 있는 경우 범위 이탈 판단은 null이다. 앱 프로세스 종료 후 학습 기록과 clock 원점을 복원하지 않는다. 입력 상태와 분석 상태는 구분하며 누락 결과·영역은 미평가다.

자동 검증: format 성공, analyze 오류 없음, 전체 테스트 31개 통과. 기본 흐름·CDT PNG 회귀, 가변 순서/개수, 학습 선행 조건과 fake clock, 5개 검사/6단계 묶음, 미지원 계획과 Mock 제출 차단, 중복/중단/늦은 응답, 확장 결과 화면과 누락 미평가를 포함한다. Android/빌드/의존성 변경이 없어 이번 APK 빌드는 미실행이다. 2단계 APK는 이번 변경을 포함하지 않는다.

사용자 수동 확인은 **미확인**이다. 기존 AVD 실행 후 최신 소스를 `flutter run -d ANDROID_DEVICE_ID`로 실행하고 다음 순서로 확인한다.

1. CDT 1/3, 빈 입력 차단·그리기·새 attempt로 다시 그리기·PNG 미리보기를 확인한다.
2. 그림 설명 2/3→SFT 3/3의 placeholder 완료로 기본 흐름을 진행한다.
3. 결과의 데모 표시, 지연 회상/처리속도/주의 미평가, 가이드라인→프로그램 목록을 확인한다.
4. partial/error 재시도, 뒤로가기·중단·배경 전환, 새 세션 초기화를 확인한다.
5. 실제 기기 감각·회전·PNG 일치 확인 결과를 기록한다. 확장 계획은 선택 UI가 없고 차단은 단위 테스트에서 확인한다.

남은 구현: 3단계 음성 녹음, 7단계 확장 검사 화면/수집기/분석 capability. 5개 구조 준비 완료를 5개 실제 수행 완료로 표시하지 않는다.

## 1. 이미 확인한 상태

Flutter 설치, counter 앱 실행, emulator 연결은 사용자 확인 사항이다. 2026-10-06 실제 repository를 확인했으며 lib/main.dart는 기본 counter 앱이었다. 기존 app shell·검사 모듈은 없었다. PPTX/PDF는 기능 참고 자료이지 컴파일 가능한 코드나 모델·콘텐츠 파일이 아니다.

## 2. 개발을 막지 않는 기본 결정

| 항목 | 초기 결정 | 바꿀 시점 |
|---|---|---|
| 플랫폼·언어 | Android 우선, 한국어 UI | iOS 요구가 생길 때 |
| 검사 범위 | 3개 검사 Mock-first | 초기 흐름 검증 후 확장 |
| 상태 관리·라우팅 | 기존 코드 유지; 없으면 ChangeNotifier/Navigator | 규모·요구 근거가 있을 때 |
| 계정·DB | 초기 없음 | 실제 데이터 저장 범위 확정 후 |
| 데이터 | 결정적인 fixture와 자체 데모 자극 | 팀 자료와 사용 조건 확인 후 |
| SDK·패키지 버전 | 현재 프로젝트 기준 | 필요한 패키지 호환성 확인 시 |

## 3. 팀에서 확정할 질문

| 결정 | 필요한 답 | 확정 전 동작 |
|---|---|---|
| CDT protocol | 시계 지시 시간, canvas/export 규격, 다시 그리기 허용, score 체계 | demo protocol, 실제 채점 없음 |
| 그림 설명 | 자극 사용 조건, 언어, 녹음 시간, 한국어 정보단위 | 자체 데모 자극·Mock |
| SFT | 범주·제한 시간·재시도·중단 기준, 한국어 유효 단어 기준 | 설정 가능한 demo protocol |
| TMT-B | 한국어 자극, 배열, 오류 수정, 시간 산정, 중단 규칙 | 후속 단계 대기 또는 명시적 데모 |
| 지연 회상 | 단어 목록·학습 횟수, 목표 지연 간격, 회상 방식·채점 | 확장 설계만 보존 |
| 모델 | 실제 가중치 경로, 입력 형태, 전처리, 라벨, 버전, 검증 집단 | fixture adapter |
| 영역·추천 | mapping rule, 규준·임계값 근거, 신뢰도 의미 | demo mapping 또는 미평가 |
| 콘텐츠 | 원본 파일, 번역·검수, 라이선스·귀속, 렌더러 적합성 | 자체 소량 데모 콘텐츠 |
| 백엔드 | 기존 repository·OpenAPI, API URL, 업로드 형식·상한 | 제안 계약 기반 로컬 Mock |
| 데이터 정책 | 동의, 보관·삭제, 접근권한, 공개 대상 | 메모리·개발 fixture만 사용 |

이 질문 전체를 첫 작업 전에 사용자에게 묻고 멈출 필요는 없다. 해당 단계에 의존하는 항목만 확인한다. 임상 규준·모델 출력·사용 조건은 임의로 확정하지 않는다.

## 4. 자동 검증

- Controller: 올바른 순서, 중복 완료 방지, 새 session 초기화, 중단·재시도, 이전 session 응답 무시.
- 결과 파싱: null score, 모르는 schema/enum, missing task, partial, 미평가 domain, LLM 실패.
- Canvas: 정규화 좌표, monotonic time, 새 attempt, 빈 제출 차단, export 실패.
- 음성: recorder interface fake로 권한·시작/정지·시간 종료·background interruption·빈 파일 테스트. emulator 녹음 품질은 별도 수동 확인.
- API: 요청 serialization, upload metadata, idempotency reuse, timeout 후 기존 job 조회, non-retryable error, cancel polling.
- 프로그램: 미지원 stimulus type, 정상 완료, 중단 시 결과 혼합 방지.
- 최소 widget test: 홈→검사 시작, Mock 순서 진행, 결과 배너·미평가 영역, 실패 후 재시도.

기본 명령은 Flutter 프로젝트 루트에서 실행한다.

```bash
dart format lib test
flutter analyze
flutter test
flutter devices
flutter run -d <실제_device_id>
```

`<실제_device_id>`는 그대로 실행하는 문자열이 아니다. devices 결과의 ID로 치환한다. assets를 선언한 pubspec.yaml이나 의존성이 바뀌면 flutter pub get을 실행한다. 파일/디렉터리가 실제로 있는지 확인해 명령 범위를 조정한다.

## 5. 첫 단계 emulator 데모 확인

1. 앱을 실행하면 counter 대신 말랑뇌 홈과 데모 모드 표시가 보인다.
2. 검사 시작→안내→CDT 데모 화면→그림 설명 데모 화면→SFT 데모 화면으로 진행한다.
3. 버튼을 빠르게 두 번 눌러도 검사 화면이 중복되거나 순서가 건너뛰지 않는다.
4. 분석 대기 후 결과에 '데모 결과 · 실제 분석 아님'이 보인다.
5. 검사별 상태, 영역별 결과, 지연 회상/처리속도/주의 미평가 표시를 확인한다.
6. 프로그램 목록을 열고 홈으로 돌아와 다시 시작한다. 이전 세션이 남아 있지 않다.
7. 검사 중 뒤로 이동해 종료하면 자원이 정리되고 다시 시작할 수 있다.
8. partial/error fixture로 결과 일부 누락·오류·재시도를 확인한다.
9. 글자 크기를 키워도 중요한 버튼이 가려지지 않고 스크롤할 수 있다.

첫 단계에서 마이크나 실제 시계 모델이 작동하지 않는 것은 계획된 범위다. 이를 실제 검사 완료로 설명하지 않는다.

## 6. 문서 갱신 규칙

결정마다 날짜, 근거, demo/real 구분, 관련 코드 경로를 남긴다. API 수정은 요청·응답·fixture·파서·테스트에 같이 반영한다. 프로젝트에 없는 파일·실행하지 않은 검증·제공되지 않은 가중치의 존재를 문서에 기록하지 않는다.

## 7. 2026-10-06 1단계 구현 결정

- Flutter 3.47.5 / Dart 3.13.4. 기존 flutter_riverpod 3.4.3, go_router 18.0.2, dio 5.11.1은 의존성만 있었으므로 유지하고 ChangeNotifier / Navigator로 구현했다. 추가 패키지는 없다.
- Android namespace/applicationId `com.example.mallang_brain`, Flutter SDK 기준 compile/min/targetSdk, Java 17 설정을 유지했다.
- 화면은 `lib/app/app.dart`, 한국어 UI 문구는 `lib/app/copy.dart`, 결과·활동 fixture는 `assets/mock/`에 둔다.
- 세션·입력 완료 상태와 분석 상태를 분리한다. 검사당 attempt ID, 세션 generation token, 분석 ID 재사용, 중복 제출 방지, best-effort cancel을 적용했다. 취소 뒤 응답은 무시한다.
- Mock 오류는 첫 조회만 실패하며 재시도는 같은 job을 조회한다. partial은 재조회해도 partial을 유지한다. 가이드라인 실패는 null + 정적 안전 안내로 처리하고 검사 결과를 유지한다.
- 입력은 placeholder이며 `completed`는 데모 버튼 완료를 의미한다. 실제 assets는 없다. 실제 API의 completed/asset 검증 계약을 만족한 것으로 간주하지 않는다.
- 결과 파서는 1.0/mock과 초기 3검사 계약만 지원한다. unknown enum/schema는 실패로 처리하고 null 점수를 보존한다. 누락 검사·영역은 성공이나 0점으로 대체하지 않는다. 미수행 영역은 미평가이며 지원 검사 결과가 없는 영역도 미평가/평가 불가로 표시한다.
- 모듈 교체 경계는 `ScreeningModule.submit/getStatus/cancel`, 활동 데이터 경계는 `ProgramRepository`다. 후속 API adapter에서 real 모드·실제 입력·서버 식별자 매핑을 추가해야 한다. 현재 서버/HTTP/LLM 구현은 없다.
- 앱이 paused/detached로 전환되면 진행 중 세션을 interrupted/cancelled로 처리한다. 복귀 후 새 검사 시작을 안내하며 임시 자원을 유지하지 않는다.
- 자동 Android debug 빌드는 수동 emulator 사용성 확인과 별개다. 현재 `flutter devices`에는 Android 연결이 없고 기존 AVD `Pixel_8`, `Pixel_8_API_35`가 있다. 새 AVD나 환경을 설치하지 않았다.

## 8. 2단계 결정과 emulator 확인 — 2026-10-09

demo/real: 실제 CDT 그림 수집 / Mock 분석. 임상 지시 시각·규준·점수 없음. 음성/서버/모델 없음.
관련 코드: `lib/features/screening/{domain/cdt_input.dart,presentation/cdt_drawing_controller.dart,presentation/cdt_input_view.dart,data/cdt_png_exporter.dart}`.
자동 검증: format 성공, analyze 문제 없음, 22개 테스트 통과, Android debug APK 빌드 성공.
생성 PNG 디코딩·픽셀 비교와 합성 PNG 파일 열기까지 확인했다. 실제 사용자 emulator 확인은 하지 않았다.

수동 확인 순서 (모두 사용자 피드백 대기):

1. 기존 AVD 실행 후 `flutter devices`, 확인된 Android ID로 `flutter run -d 실제_ID` 실행.
2. 검사 안내 → CDT에서 실제 그림 입력/데모 분석 표시, 임상 시각 미지정 안내를 읽는다. 빈 상태의 그림 제출 버튼은 비활성화돼야 한다.
3. 흰 canvas에 여러 획과 점을 그린다. 그리는 동안 페이지가 스크롤되지 않고, 손가락을 떼면 제출할 수 있는지 확인한다.
4. 화면 회전/글자 크기 변경 후 그림이 유지되고 버튼까지 스크롤할 수 있는지 확인한다. canvas 밖에서 페이지를 스크롤한다.
5. 다시 그리기를 누르면 빈 새 시도로 돌아가며 진행은 1/3인지 확인한다. 재입력 후 그림 제출을 빠르게 두 번 눌러도 그림 설명까지만 이동해야 한다.
6. 수집한 그림 확인을 열어 PNG가 실제 그린 그림과 일치하는지 본다. PNG 640×640과 그림 수집 완료·데모 분석 문구를 확인하고 뒤로 돌아온다.
7. 그림 설명/SFT는 데모 완료로 진행하고 결과의 데모 배너, 지연 회상·처리속도·주의 미평가가 유지되는지 확인한다.
8. 검사 중 뒤로가기에서 계속/중단을 확인하고, 그리는 중 앱을 배경으로 보내 복귀하면 중단 및 새 검사 안내가 보이는지 확인한다.
9. 정상/partial/error 시나리오를 각각 선택해 CDT 제출 후 기존 결과/재시도 동작을 확인한다. 앱 재시작 시 그림·세션은 복원되지 않는다.

export 실패는 fake exporter로 자동 검증했다. emulator에서 실제 export 실패를 강제로 주입하는 개발 설정은 추가하지 않았다.
합성 PNG/JSON 확인: `flutter test test/cdt_test.dart` 후 `build/cdt_preview/synthetic.png`와 `synthetic.strokes.json`을 연다.
JSON의 attempt_id, canvas, duration_ms, normalized points와 completed/cancelled 상태를 확인한다. 파일에는 합성 테스트 데이터만 있다.
