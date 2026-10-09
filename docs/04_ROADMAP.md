# 04. 개발 단계와 완료 조건

현재 상태 (2026-10-09): 1단계 Mock 흐름을 유지하며 2단계 CDT 실제 입력을 구현했다. 자동 검증과 Android debug APK 빌드는 완료했으며 사용자 emulator 수동 확인은 대기 중이다. 3단계 이후는 구현하지 않았다.

## 1단계 — Flutter Mock 전체 흐름

범위: 기존 앱 확인, 한국어 theme/home, 안내, 3개 placeholder 검사, controller/module, 분석 대기, 결과·프로그램 목록. 목표는 서버·플러그인 없이 emulator에서 연결되는 앱이다.

- [x] 기존 counter 코드, Flutter 3.47.5 / Dart 3.13.4, 의존성과 Android 설정을 확인했다. 기존 검사 구조는 없어 ChangeNotifier/Navigator로 구현했다.
- [x] 홈→안내→CDT→그림 설명→SFT→분석 대기→결과→가이드라인→목록 흐름을 widget test로 검증했다.
- [x] 데모 결과 표시, 미평가 영역 표시, 새 세션 초기화를 자동 검증했다.
- [x] 중복 탭·중단·뒤로가기·배경 전환·partial/error fixture와 재시도를 처리했다.
- [x] controller 순서·초기화·늦은 응답 무시와 결과 파싱을 검증했다.
- [x] format/analyze/test 결과와 Android debug APK 빌드 결과를 기록했다.
- [ ] 사용자 emulator 수동 확인 (실제 피드백 대기, 완료로 간주하지 않음).

## 2단계 — CDT 실제 입력

범위: canvas, strokes, monotonic time, PNG export, attempt reset, 빈 입력 차단. 분석은 아직 Mock이다.

- [x] 실제 PNG·stroke JSON·monotonic 수행 시간을 같은 attempt로 묶었다 (메모리 보관).
- [x] 0~1 좌표·monotonic 시각·320×320 논리 canvas·640×640 export를 자동 검증했다. 생성 PNG를 실제 디코딩하고 픽셀과 stroke 위치를 비교했다 (합성 테스트 입력).
- [x] 새 attempt로 다시 그리기, 이탈·배경 전환, pointer cancel, 빈 입력·export 실패·중복 제출·늦은 export 응답을 처리했다.
- [x] UI에 '실제 그림 입력', '그림 수집 완료 · 데모 분석', '데모 결과 · 실제 분석 아님'을 구분해 표시했다.
- [ ] 사용자 emulator 수동 확인: 그리기 감각·회전·실제 입력 PNG 비교는 피드백 대기.

## 3단계 — 음성 실제 입력

범위: 승인된 데모 자극, 마이크 권한, 그림 설명 녹음, SFT 타이머·녹음·중단 처리. 플러그인은 이때 추가한다.

- [ ] permission denied/permanently denied가 정상 UI로 처리된다.
- [ ] 파일 codec·sample rate·channels·duration이 서버 계약과 맞는다.
- [ ] SFT 시간이 끝나면 녹음이 한 번만 정지한다.
- [ ] 배경 전환·중단·재녹음·빈 파일·dispose를 처리한다.
- [ ] emulator 마이크 입력과 실제 Android 기기 녹음을 확인한다. 미검증 항목은 기록한다.

## 4단계 — FastAPI Mock 서버 연결

범위: 필요하면 별도 backend/에 최소 FastAPI 서버 추가. 모델·LLM은 fixture. Flutter는 실제 HTTP·multipart·polling을 사용한다.

- [ ] 서버 OpenAPI와 docs/03_API_CONTRACT.md를 맞췄다.
- [ ] emulator가 호스트 health endpoint에 접근한다.
- [ ] CDT·음성 bytes와 metadata를 업로드하고 수신 형식을 검증한다.
- [ ] job 조회·timeout·재시도·중복 생성·취소 후 응답을 처리한다.
- [ ] 서버 정지·실패·partial에서 Mock 정상 결과로 바뀌지 않는다.
- [ ] 프로그램 목록을 API로 불러온다.

## 5단계 — 실제 모델·가이드라인 어댑터

범위: 팀이 제공한 실제 모델과 전처리 코드 연결. 모델 학습 자체는 별도 연구 트랙이다.

- [ ] CDT의 score 체계·input preprocessing·model version을 확정한다.
- [ ] 한국어 음성의 ASR·전처리·특징·라벨·검증 조건을 확인한다.
- [ ] 추론·매핑·LLM 단계를 분리하고 output schema를 검증한다.
- [ ] 입력 부족·모델 실패·LLM 실패를 각각 처리한다.
- [ ] raw/ordinal score와 clinical domain 해석을 무근거로 등치하지 않는다.
- [ ] 실제와 Mock 데이터 출처가 화면·응답에서 구분된다.

연구 자료: PDF의 ViT+ordinal CDT, PROCESS-2 RF 기반 음성, ADNI TMT·회상 모델을 참고한다. 공개 자료의 모델 성능을 앱 성능으로 선언하거나 학습된 가중치가 있다고 가정하지 않는다.

## 6단계 — 인지 프로그램 1종 실행부터 확장

처음에는 자체 한국어 데모 활동 1종을 완성한다. 문항·렌더러·응답·완료 결과를 분리하고 이후 7영역 콘텐츠를 단계적으로 늘린다.

- [ ] 목록→안내→실행→완료 흐름이 동작한다.
- [ ] 프로그램 수행 결과와 screening result를 구분한다.
- [ ] 데이터의 locale·version·사용 조건을 기록한다.
- [ ] 활동별 반응시간 측정과 앱 lifecycle을 확인한다.

## 7단계 — TMT-B·지연 회상

범위: 팀이 확정한 디지털 검사 protocol을 받아 확장한다. 확정 전에는 표시된 demo protocol만 구현한다.

- [ ] 학습 단계와 지연 회상 단계가 분리돼 있다.
- [ ] 중간 과제·실제 지연 간격·범위 이탈 flag를 관리한다.
- [ ] TMT 선택 순서·오류·완료·중단·장치 정보를 기록한다.
- [ ] ADNI 입력과 앱 입력의 차이를 문서화했다.
- [ ] 3개/5개 task plan을 설정으로 선택하고 controller를 복제하지 않는다.

## 진행 기록 형식

단계 / 날짜 / 구현 파일 / 자동 검증 / 수동 검증 / 남은 제약. Codex가 테스트를 실행하지 못했다면 '미실행: 이유'로 기록한다. 사용자 emulator 확인은 실제 피드백이 있을 때만 완료 체크한다.

## 1단계 진행 기록 — 2026-10-06

- 구현 파일: `lib/main.dart`, `lib/app/{app,copy}.dart`, `lib/features/screening/{domain,data,presentation}/`, `lib/features/programs/program_repository.dart`, `assets/mock/`, `pubspec.yaml`, `test/{screening_test,widget_test}.dart`.
- 지침·문서: `AGENTS.md`, `docs/`, `prompts/`를 원본 devkit에서 루트로 복사했다. README와 이 로드맵, 결정 기록을 실제 구현 상태로 갱신했다. devkit 원본은 보존했다.
- 자동 검증: `dart format lib test` 성공 (기존 SDK dart.exe 직접 실행), `flutter pub get` 성공, `flutter analyze` No issues found, `flutter test` 12개 전부 통과, `flutter build apk --debug` 성공.
- APK: `build/app/outputs/flutter-apk/app-debug.apk`. SDK cache 쓰기 권한이 필요하여 Flutter 명령은 승인된 권한으로 실행했다. 환경 재설치·프로젝트 재생성·Android 설정 교체는 하지 않았다.
- 수동 검증: 미확인. `flutter devices`에 현재 Android 연결이 없다. 기존 AVD는 `Pixel_8`, `Pixel_8_API_35`이며 사용자가 실행 후 `docs/05_DECISIONS_AND_CHECKS.md`의 9가지 순서를 확인한다.
- 남은 제약: 실제 canvas/PNG export, 음성/타이머, 서버/API, 모델/LLM, 로그인/DB, 확장 검사, 게임 실행은 없다. 사용자 점수·임상 기준을 만들지 않았다. 세션은 메모리 기반이며 앱 종료 후 복원되지 않는다.
- 다음 구현: 2단계 CDT canvas·stroke·monotonic time·PNG export·빈 입력 차단. 분석은 계속 Mock으로 두며 실제 입력 수집 여부를 구분한다.

## 2단계 진행 기록 — 2026-10-09

- 구현 파일: `lib/features/screening/domain/cdt_input.dart`, `presentation/cdt_drawing_controller.dart`, `presentation/cdt_input_view.dart`, `data/cdt_png_exporter.dart`. 기존 `domain/models.dart`, `presentation/screening_controller.dart`, `lib/app/{app,copy}.dart`에 입력과 화면을 연결했다.
- 테스트: `test/cdt_test.dart`, `test/cdt_test_support.dart`, 기존 `test/{screening_test,widget_test}.dart`. 완료 버튼으로 CDT를 우회하는 경로를 막고 실제 pointer 입력으로 기존 흐름을 검증한다.
- 사전 확인: 현재 Flutter 3.47.5 / Dart 3.13.4, 기존 1단계 12개 테스트 통과. 기존 ChangeNotifier/Navigator와 MockScreeningModule을 유지했다. 의존성·Android 설정을 변경하지 않았다.
- 자동 검증: `dart format lib test` 성공 (기존 dart.exe 직접 실행), `flutter analyze` No issues found, `flutter test` 22개 전부 통과, `flutter build apk --debug` 성공.
- PNG 검증: 실제 encoder/decoder로 크기와 픽셀 위치, 흰 배경, 취소 획 제외, 한 점 입력을 검사했다. `build/cdt_preview/synthetic.png`와 `synthetic.strokes.json`은 합성 테스트 선만 포함하며 직접 PNG를 열어 확인했다. 앱의 실제 입력은 파일/로그/저장소에 기록하지 않는다.
- APK: `build/app/outputs/flutter-apk/app-debug.apk`. Android SDK XML 형식 버전 경고가 있었으나 빌드는 성공했다. SDK를 재설치하지 않았다.
- 수동 검증: 미확인. 현재 `flutter devices`에 Android 연결이 없다. 실제 emulator/기기에서 그리기·회전·배경 전환·PNG 미리보기는 사용자가 확인해야 한다. 1단계 사용자 수동 확인도 완료 피드백이 없다.
- 제약: 실제 그림은 메모리에만 보관되고 앱 종료/세션 종료 후 복원되지 않는다. 시각 지시·임상 채점 기준은 미확정이며 demo protocol에서 자유 시계를 그린다. 음성·서버·AI 분석은 추가하지 않았다.
- 다음 단계: 승인된 자체 데모 자극과 protocol을 사용하는 3단계 음성 입력. 이번 작업에 포함하지 않았다.
