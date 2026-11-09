# 10주차 Progress — 분석 오류별 안내·복구 개선

작성일: 2026-11-08, 한국 시간. 발표용 5장 구성과 실제 검증 근거다. 이번 범위는 **오류 복구 개선**이며 TMT-B/회상 입력·실제 모델·실제 LLM을 새로 구현한 작업이 아니다.

## 1장 · 문제와 목표

**발표 문구:** “분석 실패를 하나의 메시지로 처리하던 흐름을 개선해, 사용자가 입력을 유지한 채 재시도할 상황과 새 검사가 필요한 상황을 구분했습니다.”

| 변경 전 | 변경 후 |
|---|---|
| 연결 실패·만료·입력/결과 불일치에 같은 분석 실패 안내 | 원인을 안전한 9개 상태로 분류하고 한국어 제목·안내 표시 |
| 오류 화면에서 항상 분석 재시도 제공 | 연결 오류·대기시간 초과·일시 서버 오류는 재시도, 만료·입력/결과 불일치·최종 분석 실패는 새 검사 |
| 오류 원문을 버려 구체적인 복구 판단 어려움 | 원본 메시지 대신 오류 코드·HTTP 상태를 복구 상태로 변환. 화면/상태에 응답 원문·키를 보관하지 않음 |

다음 검사 입력 기능을 확장하기 전에, 현재 HTTP·Mock 흐름의 실패 처리와 검증 기반을 보완했다.

## 2장 · 사용자에게 보이는 변화

| 상황 | 화면 안내 요지 | 복구 동작 |
|---|---|---|
| 연결 실패 | 인터넷·서버 연결 확인, 검사 입력 유지 | 분석 재시도 / 새 검사 |
| 응답 시간 초과 | 처리가 계속될 수 있으므로 잠시 후 재시도 | 같은 분석 job 조회 또는 같은 제출 키 재사용 |
| 일시 서버 오류/요청 제한 | 잠시 기다린 뒤 다시 시도 | 사용자가 명시적으로 재시도 |
| 검사 연결 만료/요청 유실 | 이전 요청을 찾을 수 없음 | 같은 요청 재시도 차단, 새 검사 |
| 입력 파일·검사 정보 불일치 | 입력을 다시 확인해야 함 | 새 검사·재입력 |
| 결과 형식·식별자 불일치 | 확인하지 못한 결과는 표시하지 않음 | 새 검사 |
| 최종 분석 실패 | 실패를 정상 결과로 바꾸지 않음 | 새 검사 |
| 미지원 검사/전송 설정 | 안내·설정 확인 | 재시도 차단. 미지원 계획은 새 시작도 차단하고 화면 이탈 가능 |
| 기타 오류 | 원문 없이 일반 실패 안내, 입력 유지 | 명시적 분석 재시도 / 새 검사 |

아래는 현재 코드의 **합성 widget 테스트에서 생성한 화면 예시**다. 실제 기기 캡처·사용자 검사 결과가 아니다. 테스트에서는 3종 주입 계획을 사용하며 일반 앱의 5검사/6단계 기기 검증과 구분한다. 실제 그림·음성·전사·API 키는 포함하지 않는다. 테스트용 한국어 글꼴/아이콘 로딩은 앱 번들 변경이 아니다.

| 연결 실패 | 검사 연결 만료 |
|---|---|
| ![연결 실패 안내와 분석 재시도](assets/analysis_recovery/connection.png) | ![연결 만료 안내와 새 검사 시작](assets/analysis_recovery/expired.png) |

[응답 시간 초과 화면](assets/analysis_recovery/timeout.png)도 준비했다. 화면 예시는 `test/analysis_recovery_ui_test.dart`로 다시 생성할 수 있다.

## 3장 · 구현 구조와 불변조건

```mermaid
flowchart LR
    A[통신 오류 코드·HTTP 상태] --> B[안전한 오류 분류]
    B --> C[controller의 복구 가능 여부]
    C --> D[한국어 안내·허용한 버튼]
    C --> E[retry 직접 호출도 검사]
    E --> F[같은 세션·job·완료 입력 재사용]
    D --> G[필요할 때 새 세션·입력으로 시작]
```

- UI 문구, 오류 분류, 상태 전환을 분리했다. HTTP 본문 없는 404/503/504도 상태 코드로 구분한다.
- 재시도 불가능한 오류는 버튼만 숨기지 않고 controller에서도 막는다. 일시 오류처럼 보이는 본문이 404/409/422를 재시도 가능 상태로 덮지 못한다.
- 기존 idempotency·multipart 재구성·업로드 lease를 유지한다. HTTP 실패를 로컬 Mock 성공으로 바꾸지 않는다.
- 새 검사·취소 때 오류 상태를 초기화하고, 이전 세션의 늦은 오류는 무시한다.
- 새 검사 실패/취소가 기존 완료 결과를 덮지 않는다. 설명만 실패한 경우의 결과 보존·설명 재시도는 기존 독립 흐름을 유지한다.

변경 코드: [오류 상태](../../lib/features/screening/domain/analysis_failure.dart), [오류 변환](../../lib/features/screening/data/analysis_failure_mapper.dart), [HTTP 오류 정보](../../lib/core/api_client.dart), [검사 controller](../../lib/features/screening/presentation/screening_controller.dart), [화면](../../lib/app/app.dart), [문구](../../lib/app/copy.dart).

## 4장 · 검증 결과

아래는 2026-11-08에 최종 소스로 실행한 결과다. 처음 추가한 테스트의 helper/테마 import 누락으로 발생한 컴파일 오류는 수정한 뒤 다시 검증했다. 과거 성공 수를 복사한 결과가 아니다.

| 검증 | 실제 결과·근거 |
|---|---|
| `dart format lib test` | 65파일 확인, 최종 변경 2파일 정렬 |
| `flutter analyze --no-pub` | No issues found |
| `flutter test --no-pub --reporter expanded` | **193개 통과·7개 건너뜀**. 신규 오류 복구 12개는 193개에 포함 |
| 로컬 Mock 서버로 `test/http_live_test.dart` 별도 실행 | **6개 전부 통과**, 기본 실행의 live 건너뜀 6개를 별도로 확인. 전용 loopback 서버는 종료 |
| 서버 `pytest backend/tests -q` | **73개 통과**, 기존 TestClient/httpx 관련 deprecation warning 1개 |
| `flutter build apk --debug --no-pub` | 성공, 기본 로컬 Mock 모드의 `build/app/outputs/flutter-apk/app-debug.apk`. HTTP 시연은 API origin·통신 설정을 지정해 별도 실행/빌드한다. Gradle/JVM native-access·SDK XML 형식 경고가 있었으나 빌드 종료 코드 0 |
| 화면 확인 | 연결/시간 초과/만료 합성 화면 3개 생성, 한국어·아이콘 표시 확인. 320×640·글자2배의 만료 화면 조작 widget 검증 포함 |
| Android emulator/실기기 | `flutter devices`에 Android 연결 없음. 기기 수동/E2E는 미확인 |

일반 실행의 나머지 건너뜀 1개는 개발자용 콘텐츠 추출 전용이며 이번 변경에서 재실행하지 않았다. 서버 테스트는 합성 provider/MockTransport, 로컬 HTTP는 `GUIDELINE_MODE=mock`을 사용했다. 실제 OpenAI 생성·인증·진단 요청은 실행하지 않았다.

신규 테스트: [오류 변환·controller 8개](../../test/analysis_recovery_test.dart), [화면·기존 결과 보존·합성 예시 4개](../../test/analysis_recovery_ui_test.dart). 자동 검증은 화면/플랫폼을 대체한 경계가 있으므로 실기기 E2E 성공으로 합산하지 않는다.

로컬 실행 로그: `build/analysis_recovery_analyze.log`, `build/analysis_recovery_flutter_test.log`, `build/analysis_recovery_http_test.log`, `build/analysis_recovery_backend_test.log`, `build/analysis_recovery_apk.log`. build 로그·APK는 Git 제외이며 위 화면 PNG는 합성 발표 자료로 이 폴더에 복사했다.

## 5장 · 시연 순서와 남은 작업

기기 확인은 아직 미실행이다. 다음 순서는 기존 기본 앱의 D3 HTTP 흐름에서 수동 확인할 수 있는 방법이며 사용자용 시나리오 선택 UI를 추가하지 않는다.

1. 기존 Android emulator/실기기를 연결한다. 전용 FastAPI 서버를 `GUIDELINE_MODE=mock`으로 시작하고 기기에서 접근 가능한 API origin으로 HTTP 앱을 실행한다. [서버 실행 안내](../../backend/README.md)를 따른다.
2. 전송 동의 → 학습 준비 → CDT → 그림 설명/SFT 실제 입력 → TMT/회상 준비 → 결과까지 진행한다. 데모 배너·미평가를 확인한다.
3. **본인이 시작한 전용 서버만** 종료한 뒤 결과의 ‘부분 결과 다시 확인’을 누른다. 연결 실패 안내와 ‘분석 재시도’가 보여야 한다. 이전 입력을 다시 수집하지 않는다.
4. 서버를 재시작한 뒤 ‘분석 재시도’를 누른다. 서버 메모리 job이 사라졌으므로 연결 만료 안내·‘새 검사 시작’만 보여야 한다. 실제 동작을 확인하기 전에는 수동 통과로 기록하지 않는다.
5. ‘새 검사 시작’ → 새 준비 단계 → 새 입력을 확인한다. 별도로 정상 서버에서 검사→프로그램→활동 완료 흐름을 확인한다. 작은 화면·큰 글씨·권한/배경 전환도 [E2E 계획](../docs/11_E2E_TEST_PLAN.md)에 따라 확인한다.

발표 마무리 문구: “실패 원인에 맞는 안내와 복구 동작을 구현하고 자동 회귀·실제 로컬 HTTP를 검증했습니다. 현재 결과는 Mock이며 실기기 입력·오류 복구 시연은 별도 확인이 남아 있습니다.”

남은 범위는 Android 기기 E2E, 분석/설명 deadline의 monotonic 시간 개선 검토, TMT-B·학습/회상 실제 입력, 팀 모델 연결이다. 이번 작업에서 검사 protocol·임상 기준·활동 난이도 정책·콘텐츠·개인 기록 저장 방식은 변경하지 않았다.
