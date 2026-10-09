# mallang_brain

인지 기능 선별검사와 결과 안내, 인지 프로그램 제공을 목표로 하는 Flutter 기반 Android 앱입니다.

현재는 실제 검사 모델 및 백엔드 연동 전 단계로, Mock 기반 앱 흐름과 화면 구조를 우선 구현하고 있습니다.

## 주요 기능

- 시계 그리기 검사 (CDT)
- 그림 설명 검사
- 의미 유창성 검사
- 검사 결과 통합 및 안내
- 사용자 결과에 따른 인지 프로그램 제공

## Tech Stack

### Frontend

- Flutter
- Dart
- ChangeNotifier (1~3단계 실제 사용)
- 기본 Navigator (1~3단계 실제 사용)
- flutter_riverpod / go_router / Dio: 기존 의존성 유지, 현재 앱에서는 미사용

### Platform

- Android

### Backend

- FastAPI 예정

## App Flow

```text
Home
→ 검사 안내
→ CDT (실제 그리기·PNG 수집 / 데모 분석)
→ Picture Description (자체 데모 그림·실제 녹음·재생·제출)
→ Semantic Fluency (데모 범주·시간 제한·실제 녹음·재생·제출)
→ Mock 분석 대기
→ Result
→ 가이드라인
→ Cognitive Program 목록 (실행은 후속 단계)
```

## Getting Started

Flutter 개발 환경이 준비된 상태에서 프로젝트 의존성을 설치합니다.

```bash
flutter pub get
```

연결된 Android 기기 또는 Emulator를 확인합니다.

```bash
flutter devices
```

앱을 실행합니다.

```bash
flutter run
```

특정 Emulator에서 실행하려면 다음과 같이 실행할 수 있습니다.

```bash
flutter run -d emulator-5554
```

코드 정적 분석은 다음 명령어를 사용합니다.

```bash
flutter analyze
```

패키지 업데이트 상태는 다음 명령어로 확인할 수 있습니다.

```bash
flutter pub outdated
```

## Development

기능 단위로 브랜치를 생성하여 개발합니다.

```text
main
develop

feature/app-shell
feature/cdt
feature/picture-description
feature/semantic-fluency
feature/result
feature/backend
```

각 기능은 별도의 브랜치에서 개발하고, 작업 완료 후 Pull Request를 생성하여 코드 리뷰 후 통합하는 것을 기본 협업 방식으로 사용합니다.

```text
feature/*
    ↓ Pull Request
develop
    ↓ 테스트 및 통합
main
```

## Current Status

- [x] Flutter 개발환경 구축
- [x] Android Studio 및 Android SDK 설정
- [x] Android Emulator 실행 확인
- [x] Flutter 앱 Debug Build 확인
- [x] Hot Reload 동작 확인
- [x] Git 로컬 저장소 초기화
- [x] 앱 기본 구조 구현 (자동 검증 완료, 사용자 emulator 확인 대기)
- [x] Mock 기반 Screening Flow 구현 (자동 검증 완료)
- [x] CDT 실제 그림·stroke·PNG 입력 수집 (자동 검증, 사용자 확인 대기)
- [ ] 실제 CDT 분석 모델 연동
- [ ] 실제 Speech Module 연동
- [x] 그림 설명·SFT 실제 녹음/재생 입력 (자동 검증, 실제 마이크·기기 확인 대기)
- [ ] Backend API 연동
- [x] Mock 검사 결과 표시 (실제 모델 통합은 미구현)
- [ ] Cognitive Program 구현

## Planned Architecture

Flutter 앱은 전체 사용자 흐름과 UI를 담당하고, 각 Screening 기능은 독립적인 Module 형태로 구성할 예정입니다.

```text
Flutter App
    │
    ├── Home
    │
    ├── Screening
    │     ├── CDT
    │     ├── Picture Description
    │     └── Semantic Fluency
    │
    ├── Result
    │
    └── Cognitive Program
```

검사 모듈은 추후 실제 구현체로 교체할 수 있도록 공통 인터페이스 기반으로 구성할 예정입니다.

백엔드 연동 단계에서는 FastAPI를 통해 검사 데이터 처리, 모델 추론 및 결과 통합 기능을 연결할 예정입니다.

## Git Workflow

새로운 기능 개발 시 `develop` 브랜치를 기준으로 기능 브랜치를 생성합니다.

```bash
git switch develop
git pull
git switch -c feature/example
```

작업 후 커밋합니다.

```bash
git add .
git commit -m "feat: implement example feature"
```

원격 저장소에 Push합니다.

```bash
git push -u origin feature/example
```

이후 GitHub에서 `feature/example` → `develop` 방향으로 Pull Request를 생성합니다.

## Commit Convention

기본적으로 다음과 같은 Commit Message 형식을 사용합니다.

```text
feat: 새로운 기능
fix: 버그 수정
refactor: 코드 구조 개선
docs: 문서 수정
chore: 환경 설정 및 기타 작업
test: 테스트 코드
```

예시:

```text
feat: implement mock CDT screen
fix: resolve screening navigation issue
docs: update project README
chore: initialize Flutter project
```

## Project Structure

프로젝트 구조는 개발 진행에 따라 변경될 수 있습니다.

```text
lib/
├── app/
├── core/
├── features/
│   ├── home/
│   ├── screening/
│   ├── result/
│   └── program/
└── main.dart
```

## Notes

본 프로젝트에서 제공하는 인지 기능 선별검사 결과는 의료적 진단을 목적으로 하지 않습니다.

검사 결과는 인지 기능의 변화를 확인하기 위한 선별 및 안내 목적으로 사용하며, 필요할 경우 전문적인 의료기관의 인지기능 평가를 권장합니다.

## 데모 실행 (3단계)

개발 지침은 루트 `AGENTS.md`, 요구사항과 진행 기록은 `docs/`에 있습니다.
`codex_devkit/`는 제공된 원본이며 현재 진행 상태는 루트 문서를 기준으로 봅니다.

안내 화면에서 정상 / 부분 결과 / 오류 시나리오를 선택합니다. 오류 시나리오는
각 세션의 첫 분석 조회가 실패하고 같은 분석 ID로 재시도하면 정상 fixture를 반환합니다.
부분 시나리오는 재시도해도 동일한 부분 결과를 유지합니다. 실제 API가 실패했을 때
Mock으로 전환하는 동작이 아닙니다. 모든 화면 흐름은 메모리 기반입니다.

```powershell
flutter emulators --launch Pixel_8_API_35
flutter devices
flutter run -d <devices에서 확인한 Android ID>
```

검증: `dart format lib test`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.
사용자 emulator 수동 검증은 아직 확인하지 않았습니다. 확인 순서는 `docs/05_DECISIONS_AND_CHECKS.md`를 참고하세요.

## CDT 입력과 PNG 확인

시계 화면에서 직접 그린 뒤 **그림 제출**을 누릅니다. 빈 입력·손가락을 떼지 않은 획은 제출할 수 없습니다.
**다시 그리기**는 새 attempt와 새 monotonic clock으로 시작하며 기존 시도는 interrupted 기록으로 남깁니다.
**수집한 그림 확인**에서 실제 PNG를 볼 수 있습니다. 데이터는 세션 메모리에만 있고 업로드/영구 파일 저장은 하지 않습니다.
그림 설명·의미 유창성은 실제 녹음→정지→녹음 확인(재생)→제출로 진행하며 분석은 항상 결정적인 Mock입니다.

마이크 권한은 녹음 시작을 눌렀을 때 요청합니다. 자체 공원 장면 설명은 수동 정지/개발용 최대 120초, 동물 범주 SFT는 데모 제한 30초입니다. 임상 규준이 아니며 설정에서 바꿀 수 있습니다. 요청 형식은 PCM16 WAV 16000 Hz mono이고 실제 header 값을 따로 확인합니다. 제출 전에는 재녹음하면 새 attempt를 만들고 이전 파일을 정리합니다. 제출 파일은 현재 세션까지 유지하고 종료/새 세션에서 삭제합니다.

설계·형식·제약과 수동 검증은 docs/02_ARCHITECTURE.md, docs/03_API_CONTRACT.md, docs/05_DECISIONS_AND_CHECKS.md의 3단계 항목을 참고하세요. TMT-B/회상·서버·ASR/모델은 아직 미구현입니다.

`demo_cdt_v1`은 자유 시계 그리기용 데모 설정입니다. 시계 지시 시각이나 임상 점수를 정하지 않습니다.
논리 canvas 320×320을 화면에 맞춰 표시하고 export는 640×640 PNG입니다. JSON에는 0~1 좌표,
검사 시작 기준 elapsed_ms, down/move/up/cancel, stroke 상태, duration_ms와 같은 attempt_id가 포함됩니다.

2단계 당시 검증은 format/analyze, 22개 테스트, Android debug APK 빌드가 통과했습니다. 기존 APK는 2단계 산출물이며 최신 2.5단계 검증은 Progress.md를 참고하세요.
`flutter test test/cdt_test.dart`로 합성 입력의 PNG와 JSON을 `build/cdt_preview/`에 재생성할 수 있습니다.
`synthetic.png`는 검은 가로선 하나이며 취소된 획은 나타나지 않습니다. 실제 사용자 그림 파일이 아닙니다.
에뮬레이터 확인 순서는 `docs/05_DECISIONS_AND_CHECKS.md`의 2단계 항목을 따르세요. 수동 확인은 아직 미확인입니다.

검사 확장 구조는 `ScreeningPlan`/`ScreeningStep`으로 준비되어 있습니다. 기본 실행 계획은 3개 검사이며, TMT-B·지연 회상을 포함한 5개 구조는 개발·테스트용으로만 검증됩니다. 입력·분석 capability가 구현되지 않은 계획은 사용자 실행을 허용하지 않습니다. 5개 검사 구조가 준비된 것과 5개 검사를 실제 수행할 수 있는 것은 별개입니다.

진행 순서: **1 → 2 → 2.5 → 3 → 4 → 5 → 6 → 7**. [2.5단계 프롬프트](prompts/02_5_EXTENSIBILITY.md)와 [후속 안내](prompts/02_NEXT_STEPS.md)를 사용합니다. 확장 계획 선택 메뉴는 없으며 `test/extensibility_test.dart`에서 구조를 확인합니다. 단계별 기록은 검사당 하나의 입력으로 묶이고 기본 지연 목표·허용 범위는 미설정입니다.
