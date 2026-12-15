# 말랑뇌 만들기 · mallang_brain

한국어 Flutter Android 앱입니다. 인지기능 선별검사 입력 → 결과·가이드라인 → 인지 건강 활동을 연결합니다. 검사 결과만으로 치매나 경도인지장애를 확진할 수 없습니다.

## 현재 개발 상태

2026-11-20 기준, CDT·그림 설명·의미 유창성에 단어 학습·즉시 회상, TMT-B, 지연 회상 데모 입력을 연결했습니다. HTTP 서버는 설정에 따라 CDT·음성 실제 분석을 수행하고, Q5가 명시적으로 활성화되면 TMT-B·회상 통합 결과를 제공합니다. 앱이 건너뛴 검사는 미평가로 표시합니다. 인지 건강 활동은 7영역·29유형과 번들 300개 콘텐츠·검증 단위를 사용합니다.

최근 구현 기록에서는 Flutter 206개·별도 live HTTP 8개·백엔드 143개가 통과했고, 로컬 Chromium에서 합성 Q5와 프로그램 진입을 확인했습니다. 다음은 AWS 웹과 Android 실기기 전체 흐름 검증입니다. 상세 근거와 미확인 항목은 [개발 진행 현황](Progress.md), 담당·순서·완료 조건은 [다음 개발 일정](project_resources/development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md)을 참고하세요.

## 개발 문서

| 문서 | 내용 |
|---|---|
| [AGENTS.md](AGENTS.md) · [서버 가이드 진입점](말랑뇌서버가이드.md) | 프로젝트 작업 규칙·공유 서버 잠금 |
| [제품 요구사항](project_resources/docs/01_REQUIREMENTS.md) · [아키텍처](project_resources/docs/02_ARCHITECTURE.md) · [UI 가이드](project_resources/docs/08_UI_DESIGN_GUIDE.md) | 사용자 목표·설계·접근성 |
| [API 계약](project_resources/docs/03_API_CONTRACT.md) · [OpenAPI](backend/openapi.json) · [백엔드 실행](backend/README.md) | 앱과 서버 경계·실행 설정 |
| [작업별 개발 계획](project_resources/development_plan/README.md) · [로드맵](project_resources/docs/04_ROADMAP.md) | 작업 범위·단계별 완료 증거 |
| [테스트 계획](project_resources/docs/09_TEST_PLAN.md) · [AWS·Android E2E](project_resources/docs/11_E2E_TEST_PLAN.md) · [검증 기록](project_resources/docs/05_DECISIONS_AND_CHECKS.md) | 실행 절차·통과 기준·결과 |
| [인지 건강 콘텐츠](cognitive_health_data/README.md) | 번들 데이터·라이선스·웹 검토 도구 |

## 현재 기술 구성

- Flutter/Dart, ChangeNotifier와 기본 Navigator, HTTP 전송 Dio를 사용합니다. SDK 및 패키지 제약은 [pubspec.yaml](pubspec.yaml)과 [pubspec.lock](pubspec.lock)을 참고하세요.
- FastAPI는 Mock과 선택적 실제 분석을 지원합니다. `ANALYSIS_MODE=mock|http`는 앱의 통신 방식, `REAL_ANALYZERS`는 서버의 모델 선택, `GUIDELINE_MODE`는 설명 생성 방식입니다.
- 앱은 검사 결과와 개인별 활동 수준을 실행 중에 유지합니다. Android debug APK는 개발·시연용입니다.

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

안내 화면의 개발용 시나리오 선택은 제거했습니다. 정상/부분/오류 시나리오는 테스트용 주입과 서버 계약에서 유지합니다. HTTP 실패를 로컬 Mock 성공으로 바꾸지 않습니다. 서버 health와 분석 요청 확인 방법은 [서버 안내](backend/README.md)를 따릅니다.

## 입력 확인과 보관

CDT는 320×320 논리 canvas, 640×640 PNG와 stroke snapshot을 같은 attempt로 묶어 메모리에 보관합니다. 제출 후 **수집한 그림 확인**으로 봅니다. 합성 테스트 파일은 `flutter test test/cdt_test.dart` 실행 후 `build/cdt_preview/`에 생성되며 사용자 그림이 아닙니다.

그림 설명은 HTTP에서 서버 자극을 우선 사용하고 불러오지 못하면 자체 공원 그림을 표시합니다. 의미 유창성은 동물 범주·60초 데모 설정이며 조기 정지한 입력은 서버에서 평가 불가가 될 수 있습니다. 변경 위치는 [audio_input.dart](lib/features/screening/domain/audio_input.dart)의 protocol과 controller 주입 설정이며 사용자 설정 화면은 없습니다. 임상 기준이 아닙니다. PCM16 WAV 16000 Hz mono를 요청하고 요청값/recorder 보고값/파일 header 확인값을 구분합니다. 구조 검증은 발화 품질이나 서버 수용 검증이 아닙니다.

제출 전 음성 파일은 collector, 제출 후에는 세션이 소유합니다. 앱 전용 cache를 사용하며 재녹음·취소·세션 종료·새 세션에서 정리합니다. 강제 종료 잔여 파일은 다음 오디오 초기화 때 정리하므로 즉시 삭제를 보장하지 않습니다. 프로세스 종료 후 세션을 복원하지 않습니다. 실제 입력을 로그나 Git에 넣지 않습니다.

수동 확인은 [AWS·Android E2E](project_resources/docs/11_E2E_TEST_PLAN.md)를 따릅니다. 실제 수집과 **데모 결과 · 실제 분석 아님**을 구분하며 미수행 영역은 미평가로 남깁니다. CDT 미리보기 버튼은 현재 코드에 남아 있으며 제거 완료로 기록하지 않습니다.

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
    programs/                  # typed Repository·콘텐츠·회차 계획/controller·연속 화면
backend/app/                   # FastAPI·검증·분석기·가이드라인
assets/mock/                   # 결과·프로그램 fixture
test/                          # 상태·파서·수집·흐름 테스트와 fake
project_resources/docs/        # 요구사항·설계·계약·로드맵·검증
```

## 공용 서버에서 작업하기

각자의 `~/work/<이름>/Mallang_brain`은 같은 작업 트리를 가리킵니다. 공용 파일을 수정하기 전에 `mlock`으로 잠그고, 공용 Flutter 테스트와 APK 빌드 전에는 `.build`를 잠급니다. 변경 확인은 `git status --short`와 `git diff`를 사용합니다. 서버에서는 브랜치·PR 없이 작업하며, 커밋·푸시는 사용자 요청이 있을 때 수행합니다. [서버 가이드](말랑뇌서버가이드.md)
