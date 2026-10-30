# 말랑뇌 만들기 · mallang_brain

한국어 Flutter Android 앱입니다. 인지기능 선별검사 입력 → 결과·가이드라인 통합 화면 → 연속 인지 건강 프로그램을 연결합니다. 치매·MCI 확진 도구가 아니며 현재 분석은 결정적인 Mock입니다.

## 현재 개발 상태

2026-10-23: 검사 결과 기반 다영역·적응형 프로그램을 연결했습니다. 20유형의 실행기를 재사용하고, 여러 영역을 골고루 포함하면서 평가된 보강 영역의 활동을 더 구성합니다. 별도 연습 문제와 수동 난이도 선택 없이 안내→활동→회차 결과로 진행합니다. 난이도는 유형별 오답률로 자동 조절하며 예상 약 15분은 구성 목표입니다. 시간 도달로 강제 종료하지 않습니다. 한국어 ‘연관 단어 기억하기’도 포함합니다. 전체 원문 데이터셋 연결과 이번 수정의 사용자 emulator 확인은 남아 있습니다. [설계·콘텐츠 제약](docs/06_MODULE_INTEGRATION.md), [자동 검증·수동 확인](docs/05_DECISIONS_AND_CHECKS.md).

4단계 HTTP 연결 후 결과·가이드라인을 통합했고, 이전 13개 활동 흐름은 현재 20유형을 사용하는 적응형 회차로 교체했습니다. 서버의 GUIDELINE_MODE=openai 설정으로 고정 Mock 결과를 설명하는 OpenAI 가이드라인도 생성할 수 있습니다. 키·모델 설정과 [서버 실행 안내](backend/README.md)를 확인하세요. 실제 유료 OpenAI 호출·기기 수동 확인은 미확인이며 선별 모델·TMT/회상 실제 입력은 아직 미구현입니다.

```text
한국어 홈 → 검사 안내
→ 단어 학습 준비 (placeholder)
→ CDT 실제 그리기·PNG 미리보기
→ 자체 그림 설명 녹음·재생·제출
→ SFT 데모 동물 범주·타이머·녹음·재생·제출
→ TMT-B 준비 → 회상 준비 (placeholder · 실제 입력/분석 없음)
→ 로컬 또는 HTTP Mock 분석 → 결과·가이드라인 한 화면
→ 인지 건강 프로그램 시작! → 시작! → 안내·자동 난이도의 다양한 활동 → 오늘 활동 완료
```

기본 검사 흐름은 **5개 검사·6개 진행 단계**이며 CDT·음성 3종만 실제 입력입니다. TMT-B·지연 회상 검사는 준비 화면입니다. 결과·가이드라인 다음에 프로그램을 시작합니다. 프로그램의 단어 학습→중간 활동→회상은 실제 연습 흐름이며 선별검사 구현과 별개입니다. 미평가면 균형 회차를 제공합니다. 유형별 난이도·수행·시간 이력은 앱 실행 중 이어 쓰고 프로세스 종료 후 초기화합니다. 개발용 전체 유형 진입은 debug에만 표시합니다.

## 개발 문서 읽는 순서

| 순서 | 문서 | 용도 |
|---|---|---|
| 1 | [AGENTS.md](AGENTS.md) | 작업 규칙과 변경·검증 기준 |
| 2 | [제품 요구사항](docs/01_REQUIREMENTS.md) | 목표, 자료 근거, 임상·콘텐츠 제약 |
| 3 | [검증 체크리스트](docs/05_DECISIONS_AND_CHECKS.md) | 실제 검증 이력과 사용자 확인 순서 |
| 4 | [아키텍처](docs/02_ARCHITECTURE.md) | 실제 코드 위치, 계획/단계, 입력·분석 경계 |
| 5 | [API 계약](docs/03_API_CONTRACT.md) | 실제 HTTP/OpenAI 설명 계약과 과거 제안의 구분 |
| 6 | [로드맵](docs/04_ROADMAP.md) | 단계별 범위·완료 조건·진행 기록 |
| 7 | [결정·검증 체크리스트](docs/05_DECISIONS_AND_CHECKS.md) | 설계 근거, 팀 협의 사항, 최신 수동 확인 순서 |
| 8 | [모듈 연결 설계](docs/06_MODULE_INTEGRATION.md) | 스크리닝·퀴즈 데이터셋 프로그램·LLM의 확장성 점검과 후속 연결 책임 |

[개발 일정](docs/07_DEVELOPMENT_SCHEDULE.md)과 [FastAPI 실행 안내](backend/README.md)에서 다음 작업·설정·서버 테스트를 확인합니다.

[UI 디자인 가이드와 적용 계획](docs/08_UI_DESIGN_GUIDE.md)은 참고 이미지 기반의 공통 화면 규칙·현재 차이·화면별 수정 방향·검증 기준을 정리합니다. 디자인 적용은 아직 미착수입니다.

실제 기준은 루트 코드와 문서입니다. 입력 확인 방법은 아래 입력 확인 절과 검증 체크리스트를 참고합니다.
`codex_devkit/` 원본은 구현 상태의 기준으로 사용하지 않습니다. 현재 진행 요약은 [Progress.md](Progress.md), 상세 상태는 루트 로드맵·검증 문서를 따릅니다. Progress는 사용자 요청으로 다시 작성했으며 삭제된 prompts는 재생성하지 않았습니다.

## 다음 작업과 프롬프트

초기 개발 계획은 **1 → 2 → 2.5 → 3 → 4 → 5 → 6 → 7**입니다. 이후 채팅 요청으로 통합 결과·가이드라인과 적응형 프로그램을 연결했습니다. 단계 번호가 전체 완료를 뜻하지 않습니다. 정책 수치는 개발용 설정이며 임상 기준이 아닙니다.

다음은 최신 앱 수동 확인과 추가 한국어 콘텐츠 확보입니다. 실제 선별 모델은 팀 자료가 필요하며 TMT-B/회상 검사 입력은 7단계에 남아 있습니다. 자동 검증과 수동 순서는 [최신 체크리스트](docs/05_DECISIONS_AND_CHECKS.md)를 따릅니다.

세 모듈 연결은 [연결 설계](docs/06_MODULE_INTEGRATION.md)를 따릅니다. HTTP adapter·typed 카탈로그·로컬 활동 실행기와 OpenAI 설명 생성/조회/재시도를 연결했습니다. 실제 선별 분석과 활동 기록의 서버 영구 저장은 후속입니다. 활동 성적은 검사 점수와 분리합니다.

[cognitive_quizzes_7_domains](cognitive_quizzes_7_domains/README_ko.md)를 참고한 20유형과 기존 한국어 유추·지식 문항/기억 단어를 공통 콘텐츠 경계로 사용합니다. 원문 59,388행 전체 연결은 아닙니다. 단순 반응은 지원 수준 하나, 고정 문항이 적은 유형은 낮은 상한을 두었습니다. 출처·변형·추가 자료는 [연결 설계](docs/06_MODULE_INTEGRATION.md)를 따릅니다.

## 현재 기술 구성

- Flutter 3.47.5 / Dart 3.13.4: 2026-10-14 로컬 SDK 확인. 실제 제약과 잠금 버전은 [pubspec.yaml](pubspec.yaml) / [pubspec.lock](pubspec.lock)을 따릅니다.
- ChangeNotifier + 기본 Navigator, HTTP 전송은 Dio를 사용합니다. 기존 Riverpod/go_router는 미사용입니다.
- 음성: record 7.1.1, permission_handler 13.0.2, path_provider 2.1.6, audioplayers 6.8.1 잠금 버전. 플랫폼 adapter와 테스트 fake를 분리합니다.
- Android compileSdk 37. min/target SDK는 현재 Flutter 설정을 사용합니다. release signing은 아직 debug 키이므로 배포 준비 완료가 아닙니다.
- FastAPI Mock·OpenAPI·Dio와 선택적 OpenAI Responses 어댑터를 사용합니다. Python 3.14.8, 잠금 버전은 backend/requirements.txt를 따릅니다. 실제 ASR/선별 모델·로그인·DB는 없습니다. LLM 실제 호출은 별도 키·모델 설정과 확인이 필요합니다.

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

그림 설명은 자체 공원 장면·수동 정지·개발용 최대 120초, SFT는 동물 범주·30초 데모 설정입니다. 변경 위치는 [audio_input.dart](lib/features/screening/domain/audio_input.dart)의 protocol과 controller 주입 설정이며 사용자 설정 화면은 없습니다. 임상 기준이 아닙니다. PCM16 WAV 16000 Hz mono를 요청하고 요청값/recorder 보고값/파일 header 확인값을 구분합니다. 구조 검증은 발화 품질이나 서버 수용 검증이 아닙니다.

제출 전 음성 파일은 collector, 제출 후에는 세션이 소유합니다. 앱 전용 cache를 사용하며 재녹음·취소·세션 종료·새 세션에서 정리합니다. 강제 종료 잔여 파일은 다음 오디오 초기화 때 정리하므로 즉시 삭제를 보장하지 않습니다. 프로세스 종료 후 세션을 복원하지 않습니다. 실제 입력을 로그나 Git에 넣지 않습니다.

수동 확인은 [검증 문서](docs/05_DECISIONS_AND_CHECKS.md)의 OpenAI·통합 흐름 항목을 우선하고, 아래 과거 입력 체크리스트는 참고합니다. 실제 수집과 **데모 결과 · 실제 분석 아님**을 구분하며 미수행 영역은 미평가로 남깁니다. CDT 미리보기 버튼은 현재 코드에 남아 있으며 제거 완료로 기록하지 않습니다.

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
backend/app/                   # FastAPI Mock·검증·OpenAI 가이드라인 어댑터
assets/mock/                   # 결과·프로그램 fixture
test/                          # 상태·파서·수집·흐름 테스트와 fake
docs/                          # 요구사항·설계·계약·로드맵·검증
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
