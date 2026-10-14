# 말랑뇌 만들기 · mallang_brain

한국어 Flutter Android 앱입니다. 인지기능 선별검사 입력 → 결과 설명 → 인지 활동 목록을 연결합니다. 치매·MCI 확진 도구가 아니며 현재 분석은 결정적인 Mock입니다.

## 현재 개발 상태

2026-10-15 루트 코드와 문서를 대조했습니다. **1·2·2.5·3단계 구현**, **4~7단계 미구현**입니다. 마지막 앱 자동 검증은 2026-10-09의 테스트 54개 통과·analyze 오류 없음·debug APK 성공 기록입니다. 문서 정리와 확장성 점검에서 앱 검증을 다시 실행하지 않았습니다. 사용자 emulator/실기기 수동 확인은 미확인입니다.

```text
한국어 홈 → 검사 안내
→ CDT 실제 그리기·PNG 미리보기
→ 자체 그림 설명 녹음·재생·제출
→ SFT 데모 동물 범주·타이머·녹음·재생·제출
→ Mock 분석 → 결과 → 가이드라인 → 프로그램 목록
```

기본 실행은 3개 검사입니다. TMT-B·지연 회상까지 **5개 검사 구조는 준비**됐지만 입력/분석 capability가 없어 확장 계획은 시작할 수 없습니다. 실제 수행 화면은 7단계 범위입니다. Flutter 앱의 프로그램은 목록만 있고 실행 게임은 아직 없습니다.

## 개발 문서 읽는 순서

| 순서 | 문서 | 용도 |
|---|---|---|
| 1 | [AGENTS.md](AGENTS.md) | 작업 규칙과 변경·검증 기준 |
| 2 | [제품 요구사항](docs/01_REQUIREMENTS.md) | 목표, 자료 근거, 임상·콘텐츠 제약 |
| 3 | [Progress.md](Progress.md) | 현재 구현 상태와 실제 검증 이력 |
| 4 | [아키텍처](docs/02_ARCHITECTURE.md) | 실제 코드 위치, 계획/단계, 입력·분석 경계 |
| 5 | [API 계약](docs/03_API_CONTRACT.md) | 구현된 로컬 serializer와 미구현 HTTP 제안의 구분 |
| 6 | [로드맵](docs/04_ROADMAP.md) | 단계별 범위·완료 조건·진행 기록 |
| 7 | [결정·검증 체크리스트](docs/05_DECISIONS_AND_CHECKS.md) | 설계 근거, 팀 협의 사항, 최신 수동 확인 순서 |
| 8 | [모듈 연결 설계](docs/06_MODULE_INTEGRATION.md) | 스크리닝·퀴즈 데이터셋 프로그램·LLM의 확장성 점검과 후속 연결 책임 |

실제 기준은 루트 코드와 문서입니다. 입력 확인 방법은 아래 입력 확인 절과 검증 체크리스트를 참고합니다.
`codex_devkit/`는 현재 폴더에 없으며, 원본이 다시 제공되더라도 구현 상태의 기준으로 사용하지 않습니다. Progress는 현재 요약, 로드맵은 단계별 완료 조건, 검증 문서는 확인 방법을 담당합니다.

## 다음 작업과 프롬프트

진행 순서는 **1 → 2 → 2.5 → 3 → 4 → 5 → 6 → 7**입니다. [후속 프롬프트 안내](prompts/02_NEXT_STEPS.md)에서 필요한 전용 파일 하나를 선택합니다. 완료된 단계의 프롬프트는 현재 구현을 보존하고 누락·오류만 보완하는 데 사용합니다.

지금은 [현황·회귀 검증 프롬프트](prompts/00_REVIEW_AND_VERIFY.md)와 3단계 수동 체크리스트로 입력을 확인한 뒤, 다음 개발 범위인 [4단계 FastAPI Mock HTTP 연결](prompts/04_MOCK_HTTP.md)을 사용합니다. 수동 피드백이 없어도 자동 검증과 독립적인 개발은 진행할 수 있으나 수동 확인 상태를 완료로 바꾸지 않습니다.

향후 세 모듈 연결은 [확장성 점검과 연결 설계](docs/06_MODULE_INTEGRATION.md)를 따릅니다. 검사 계획·분석 인터페이스는 준비돼 있지만 실제 모드 파서·추천/버전 보존·프로그램 repository 주입·typed 콘텐츠/가이드라인은 보완이 필요합니다. LLM은 서버에서 확정 결과를 설명하고 퀴즈 활동 성적은 검사 결과와 분리합니다.

[cognitive_quizzes_7_domains](cognitive_quizzes_7_domains/README_ko.md)에 원문 문항 59,388행, 과제 소스 19종, 별도 한국어 브라우저 demo 13개가 제공됐습니다. Flutter에는 아직 연결되지 않았습니다. [연결 설계의 퀴즈 절](docs/06_MODULE_INTEGRATION.md)에 실제 포맷·7영역 alias·품질 검수·renderer 계획을 반영했습니다. 6단계 첫 대상은 제공 demo의 **2×2 모양 회전 2문항**이며 이후 요청 범위에 따라 나머지 유형과 검수한 원문을 연결합니다.

## 현재 기술 구성

- Flutter 3.47.5 / Dart 3.13.4: 2026-10-14 로컬 SDK 확인. 실제 제약과 잠금 버전은 [pubspec.yaml](pubspec.yaml) / [pubspec.lock](pubspec.lock)을 따릅니다.
- ChangeNotifier + 기본 Navigator. 기존 Riverpod/go_router/Dio 의존성은 현재 앱에서 미사용입니다.
- 음성: record 7.1.1, permission_handler 13.0.2, path_provider 2.1.6, audioplayers 6.8.1 잠금 버전. 플랫폼 adapter와 테스트 fake를 분리합니다.
- Android compileSdk 37. min/target SDK는 현재 Flutter 설정을 사용합니다. release signing은 아직 debug 키이므로 배포 준비 완료가 아닙니다.
- backend/OpenAPI·HTTP 분석 adapter·ASR·실제 모델·LLM·로그인·DB는 없습니다.

## 실행과 검증

기존 Flutter 프로젝트를 그대로 사용합니다.

```powershell
flutter pub get
flutter devices
flutter run -d emulator-5554
```

마지막 줄은 `flutter devices`에서 확인한 Android ID로 바꿉니다. AVD가 꺼져 있으면 기존 AVD를 먼저 실행합니다. 새 플러그인 반영은 hot reload 대신 앱을 완전히 재시작합니다.

```powershell
dart format lib test
flutter analyze
flutter test
# Android 설정·플러그인·빌드 변경 시
flutter build apk --debug
```

APK 경로는 `build/app/outputs/flutter-apk/app-debug.apk`입니다. 현재 APK가 최신 소스와 일치하는지는 해당 빌드 실행 결과로 판단합니다. 과거 성공이나 파일 존재만으로 새 검증을 완료 처리하지 않습니다.

안내 화면에서 정상/부분 결과/오류 Mock 시나리오를 선택합니다. 오류는 첫 조회가 실패하고 같은 분석 ID로 재시도하면 성공 fixture를 반환합니다. 부분 결과는 재조회해도 부분 상태를 유지합니다. 네트워크 실패를 Mock 성공으로 바꾸는 기능은 없습니다.

## 입력 확인과 보관

CDT는 320×320 논리 canvas, 640×640 PNG와 stroke snapshot을 같은 attempt로 묶어 메모리에 보관합니다. 제출 후 **수집한 그림 확인**으로 봅니다. 합성 테스트 파일은 `flutter test test/cdt_test.dart` 실행 후 `build/cdt_preview/`에 생성되며 사용자 그림이 아닙니다.

그림 설명은 자체 공원 장면·수동 정지·개발용 최대 120초, SFT는 동물 범주·30초 데모 설정입니다. 변경 위치는 [audio_input.dart](lib/features/screening/domain/audio_input.dart)의 protocol과 controller 주입 설정이며 사용자 설정 화면은 없습니다. 임상 기준이 아닙니다. PCM16 WAV 16000 Hz mono를 요청하고 요청값/recorder 보고값/파일 header 확인값을 구분합니다. 구조 검증은 발화 품질이나 서버 수용 검증이 아닙니다.

제출 전 음성 파일은 collector, 제출 후에는 세션이 소유합니다. 앱 전용 cache를 사용하며 재녹음·취소·세션 종료·새 세션에서 정리합니다. 강제 종료 잔여 파일은 다음 오디오 초기화 때 정리하므로 즉시 삭제를 보장하지 않습니다. 프로세스 종료 후 세션을 복원하지 않습니다. 실제 입력을 로그나 Git에 넣지 않습니다.

수동 확인은 [검증 문서](docs/05_DECISIONS_AND_CHECKS.md)의 최신 3단계 항목을 따릅니다. 실제 수집과 **데모 결과 · 실제 분석 아님**을 구분하며 미수행 영역은 미평가로 남깁니다.

## 실제 코드 위치

```text
lib/
  main.dart
  app/                         # app.dart 화면·copy.dart UI 문구
  features/
    screening/
      domain/                  # models·plan·module·CDT/audio 계약
      data/                    # Mock·PNG export·audio adapter·WAV 검증
      presentation/            # session/입력 controller·입력 화면
    programs/program_repository.dart
assets/mock/                   # 결과·프로그램 fixture
test/                          # 상태·파서·수집·흐름 테스트와 fake
docs/                          # 요구사항·설계·계약·로드맵·검증
prompts/                       # 단계별 구현·검증·오류 수정 요청
```

## Git 작업

기능 브랜치 → Pull Request → 통합 흐름은 팀 브랜치 규칙에 맞춥니다. 커밋 전 변경 내용을 확인합니다.

```powershell
git status --short
git diff
git add .
git diff --cached --stat
git commit -m "docs: 개발 문서와 단계별 프롬프트 정리"
```

접두사는 `feat`, `fix`, `refactor`, `docs`, `test`, `chore`를 사용합니다. 문서 변경만으로 다음 단계 구현 완료를 기록하지 않습니다.
