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
- Riverpod
- go_router
- Dio

### Platform

- Android

### Backend

- FastAPI 예정

## App Flow

```text
Home
→ CDT
→ Picture Description
→ Semantic Fluency
→ Result
→ Cognitive Program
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
- [ ] 앱 기본 구조 구현
- [ ] Mock 기반 Screening Flow 구현
- [ ] 실제 CDT Module 연동
- [ ] 실제 Speech Module 연동
- [ ] Backend API 연동
- [ ] 검사 결과 통합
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