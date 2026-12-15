# 05. 확정 사항·질문·검증 체크리스트

## Q5 데모 입력·HTTP 검증 — 2026-11-20

[당일 로드맵 기록](04_ROADMAP.md#q5-앱-연동-계획--2026-11-20)에 Flutter analyze, Flutter 206개 통과·9개 건너뜀, 별도 로컬 HTTP 8개, 백엔드 143개 통과가 남아 있다. 로컬 Chromium은 CDT·음성을 건너뛰고 Q5 결과와 프로그램 시작을 확인했다. 문서 정리 작업에서 `GUIDELINE_MODE=mock REAL_ANALYZERS= backend/.venv/bin/python -m pytest backend/tests -q -p no:cacheprovider`로 백엔드 143개 통과를 다시 확인했다. 외부 PC AWS 웹 전체 회차·Android 실기기·Bedrock 생성은 미확인이다. [AWS·Android E2E 계획](11_E2E_TEST_PLAN.md)

## 분석 오류별 안내·복구 검증 — 2026-11-08

구현: `domain/analysis_failure.dart`, `data/analysis_failure_mapper.dart`, `core/api_client.dart`, screening controller와 `app/{app,copy}.dart`. 안전한 오류 상태·HTTP status를 유지하고 연결/시간 초과/일시 오류의 재시도와 만료·무효 입력/결과·최종 실패의 새 검사를 구분했다. 원본 예외/응답·개인 입력·키를 UI에 표시하지 않는다. 기존 multipart·idempotency·lease·설명 독립 흐름은 유지한다.

검증: Flutter 3.47.5/Dart 3.13.4 기존 SDK. `dart format lib test` 65파일, `flutter analyze --no-pub` No issues found, `flutter test --no-pub --reporter expanded` **193개 통과·7개 건너뜀**. 새 오류 변환/controller 8개·화면 4개는 통과 수에 포함한다. 기본 실행에서 건너뛴 live HTTP 6개는 일회용 loopback FastAPI Mock 서버로 별도 **6개 통과** 후 서버를 종료했다. 서버 `pytest backend/tests -q` **73개 통과**, 기존 TestClient/httpx deprecation warning 1개. 추출 전용 건너뜀 1개는 이번에 미실행이다.

추가 확인: 최종 debug APK 빌드 성공(Gradle/JVM native-access·SDK XML 형식 경고, 종료 코드 0). 연결/시간 초과/만료 합성 widget 화면 3개 생성·한국어/아이콘 확인, 320×640·글자2배의 만료 화면과 새 검사 조작 포함. 처음 추가 테스트의 helper/테마 import 누락은 수정 후 최종 analyze·전체 테스트를 다시 통과했다.

수동 확인: `flutter devices`에 Windows·Chrome·Edge만 있고 Android는 연결되지 않았다. 기기 권한/마이크·OS 중단·전체 E2E는 미확인이다. [Progress 자료](../progress/2026-11-08_ANALYSIS_RECOVERY.md)의 전용 서버 종료→부분 결과 재조회→연결 오류→서버 재시작→재시도→만료 안내→새 검사 순서로 확인한다. 화면 예시는 실제 기기/사용자 데이터가 아니다. 실제 OpenAI 생성/인증/진단 요청은 실행하지 않았다. 개인 기록/콘텐츠 정책과 기존 Android 개발 네트워크 설정의 사용자 변경은 유지했다.

로그: `build/analysis_recovery_{analyze,flutter_test,http_test,backend_test,apk}.log`. [신규 상태/계약 테스트](../../test/analysis_recovery_test.dart), [신규 화면/예시 테스트](../../test/analysis_recovery_ui_test.dart). 이 검증은 오류 복구 범위이며 실제 모델·D5 구현·기기 E2E 완료를 뜻하지 않는다.

## Use case·E2E·소프트웨어 공학 적용 — 2026-11-07 · 문서 작업

[Use case](10_USE_CASES.md) 10개와 BDD 인수 조건 10개, [E2E](11_E2E_TEST_PLAN.md) 18개를 작성했다. [공학 산출물](12_SOFTWARE_ENGINEERING.md)에 요구사항 추적 16개, 실제 controller 상태 전이, 의사결정표, 동등 분할/경계값, 환경 pairwise, 위험 분석 9개, 기존 결정 ADR·변경 영향·준비/완료 기준을 연결했다.

코드에서 `integration_test/`·runner 의존성 부재, moduleFactory 주입 시 실행 계획 차이, HTTP 카탈로그/번들 문항의 별도 경계, 분석 timeout의 wall-clock 사용을 확인했다. 이는 준비/설계 검토 항목이며 기기 실패를 재현하거나 수정했다는 보고가 아니다. 실제 모델·LLM 보류와 개인 데이터 비저장 정책을 유지한다.

이번에는 문서 분석·명세만 추가했다. 앱/서버/테스트/CI·새 의존성 구현, 앱 suite·APK·기기 E2E 실행은 하지 않았다. 문서 검증: 변경 10문서의 로컬 링크 188개·UTF-8·표 열 수/코드 fence, RQ/UC/AC/E2E/PAIR/RISK/ADR ID 고유성·교차 참조, 6행으로 두 축 값 조합 40개를 모두 포함하는 pairwise 구성, `git diff --check`를 확인했다. 아래 과거 자동/수동 결과의 날짜·통과 상태는 바꾸지 않는다.

## 테스트 계획 보강 — 2026-11-07 · 문서 작업

앞으로 실행할 검증의 기준은 [테스트 계획](09_TEST_PLAN.md)이다. 실제 `test/`·`backend/tests/`·콘텐츠 도구와 기존 기록을 대조해, 새 TMT-B/회상 입력·시간 경계값·5종 HTTP 왕복·권한/중단·재시작/정리·콘텐츠 검수·시연 판정을 보강했다. 현재 3종 실제 입력(D3), 향후 5종 입력(D5), 자료 제공 후 모델(M)을 구분하고 기존/신규/자료·기기 대기 상태와 실행 결과 양식을 명시했다.

이번 요청은 테스트 계획 문서화다. 앱·서버 코드/테스트/CI를 추가하거나 자동 suite·APK·emulator/실기기·실제 LLM을 새로 실행하지 않았다. 과거 통과 수·기기 미확인 상태는 갱신하지 않는다. 문서 검증은 변경 7문서의 로컬 링크 140개·기존 파일 참조·UTF-8, 기능/계약 32개+수동 10개 사례 ID 고유성, `git diff --check`를 확인했다. 아래 날짜별 기록은 각 작업 당시의 실제 결과다.

## 퀴즈 검토 정적 배포 준비 — 2026-11-01

GitHub Pages용으로 화면/데이터/이미지를 상대 경로로 제공하고 `build_quiz_review_site.py`와 build→deploy workflow를 추가했다. 공개 artifact는 HTML/JS/CSS·표본/카탈로그/개념/출처 JSON·NOTICE·프로젝트 LICENSE·PNG 60개·`.nojekyll` 총 70파일이다. 기존 로컬 전용 서버도 유지한다. 원본 자료·서버·비밀키·사용자/검토 기록을 복사하지 않으며 검토 메모는 각 브라우저 localStorage와 기존 JSON 교환에만 남긴다.

Python 13개 통과: 원본 내용/출처 바이트 보존, 생성 반복, 원본/관련 없는 출력 경로 거부, 오래된 표본 거부, 실제 정적 HTTP 하위 경로의 JSON·이미지 응답을 포함한다. Chrome 첫 실행은 환경의 GPU 프로세스 오류로 실패했고 새 격리 headless 프로필/테스트 전용 옵션 재실행에서 `/Mallang_brain/` 하위 경로 648확인 통과. 공개 파일에는 테스트 harness를 포함하지 않았다. GitHub Pages 원격 배포·사용자 수동 확인은 미실행이며 완료로 기록하지 않는다. Flutter/Android/의존성 변경이 없어 앱 format/analyze/test/APK는 이번에 재실행하지 않았다. [실행 절차](../../cognitive_health_data/README.md#github-pages로-공유하기), [workflow](../../.github/workflows/quiz-review-pages.yml).

## 퀴즈 내용 웹 검토 — 2026-11-01

`cognitive_health_data/review/`와 `tools/{export_quiz_review,serve_quiz_review,test_quiz_review}.py`, 추출 전용 `test/export_quiz_review_test.dart`를 추가했다. 앱 코드·콘텐츠·pubspec·Android는 변경하지 않았다. 실제 앱 생성기의 자극을 추출하고 웹 조회만 Python/브라우저로 수행한다. 생성형은 표본임을 표시한다. 소스·카탈로그 SHA/버전을 검사하고 JSON의 LF를 `.gitattributes`로 고정해 Windows 체크아웃 후 checksum 차이를 방지한다.

실제 검증: 추출 테스트 1개(300개 카탈로그 ID 일치·29유형·정답 범위·이미지), Python 9개(콘텐츠·서버 허용 경로·경로 이탈/원본/비밀 파일 차단·POST 미지원·오래된 추출 차단), Chrome 648확인(300개+기존 11유형 렌더링·필터/빈 상태·실제 PNG·정답 가림/확인·학습·격자/Net·영역/지원 수준 표시·로컬 메모) 통과. 브라우저 테스트는 기존 검토 메모를 복원한다. format 61파일 변경 0, analyze 오류 없음, 전체 Flutter **181개 통과·7개 건너뜀**(6 live HTTP+추출 전용 1개). `build/quiz_review_{export,analyze,flutter_test}.log`, `build/quiz_review/browser-smoke.html`, `build/quiz_review/quiz-review.png`에 로컬 산출물 기록.

사용자 브라우저 수동 확인·모바일 기기·실제 반응시간·임상 검증은 미확인이다. APK/실제 HTTP 백엔드/유료 LLM 호출은 이번 작업에서 실행하지 않았다. [실행·메모 보관·재추출](../../cognitive_health_data/README.md)을 참고한다.

## UI 개편 자동 검증 — 2026-10-30

공통 테마/카드/배지/진행/버튼을 홈·검사·결과/가이드라인·프로그램 실행/완료에 적용했다. 일반 프로그램 진입은 검사를 요구하고, 앱 범위 메모리에 최근 완료/부분 결과와 유형별 수준을 유지한다. 새 검사 중단·홈 복귀로 이를 지우지 않으며 앱 재실행 시 초기화한다. 원본 그림/음성은 기존 검사 세션이 정리한다.

실제 실행: `dart format lib test` 60파일, `flutter analyze --no-pub` No issues found, `flutter test --no-pub --reporter expanded` **181개 통과·live HTTP 6개 건너뜀**, 최종 `flutter build apk --debug --no-pub` 성공. 로그는 `build/ui_test.log`, `build/ui_apk.log`에 있다. Gradle/JVM native-access 경고는 있었지만 빌드는 성공했다. Android/의존성/백엔드·자극색/정답/protocol·반응시간/난이도 정책은 변경하지 않았다. 실제 OpenAI 요청은 수행하지 않았다.

새 검증은 320×640·글자 2배의 검사/부분 결과/진입·중단·재진입과 전체 제목 줄바꿈, 새 테마의 29유형 UI 및 고정 반응 버튼, 기존 CDT·음성·HTTP 동의·분석/가이드라인 실패 복구를 포함한다. `build/ui_preview/{home,result,program}.png`는 합성 입력/fixture로 생성한 예시다. 로컬 한국어 글꼴을 테스트에서만 읽고 앱에 포함하지 않는다.

사용자 emulator/실기기 검증은 **미확인**이다. [확인 순서](../development_plan/01_UI_REDESIGN.md)의 홈 프로그램→검사 안내→5검사/6단계→결과·가이드라인→프로그램→완료→홈 재진입, 시스템 글자 확대·권한/오류·배경 전환을 확인한다. 실제 기기 대비·한국어 글꼴·터치·마이크 확인을 자동 widget 성공으로 대체하지 않는다. 이하 같은 날짜의 콘텐츠/폴더 작업은 당시 기록이다.

## 데이터 폴더 통합 검증 — 2026-10-30

`cognitive_health_data/`에 데이터·도구를 통합했다. 이동 직후 597파일의 SHA256 일치를 확인했고, 경로를 재생성한 뒤에도 그림·원본 과제/라이선스·개발 원본·선별 설정·폐기 이력 571파일의 내용은 동일했다. 카탈로그/개념 파일/생성 Dart/인덱스의 참조 경로와 checksum은 새 경로로 갱신했다. 연구 문서 원문은 수정하지 않았다.

실제 실행: 새 경로의 Python 검사 5개 통과, Dart format 57파일(경로 변경 3파일 포맷), `flutter analyze --no-pub` 오류 없음, `flutter test --no-pub --reporter expanded` **175개 통과·live HTTP 6개 건너뜀**. 앱용 300단위·60이미지·29유형과 기존 검사/결과 흐름이 유지된다. 일반 문서의 로컬 링크 누락 0개, `raw/`의 Git 제외를 확인했다. 로그는 `build/data_consolidation_{analyze,test}.log`에 있다. 사용자 emulator·실제 모델·유료 LLM 호출은 미실행이다.

`flutter build apk --debug --no-pub` 성공(Gradle native access 경고 있음). APK ZIP에는 새 bundled 파일 65개·PNG 60개가 포함되고 raw/references/curation/tools 및 이전 asset 경로는 0개였다. 자산 원본 2,814,443바이트·압축 1,986,602바이트, 전체 debug APK 175,343,061바이트. 경로 이동 전 직전 debug APK보다 910바이트 증가했으며 문항 수/이미지는 동일하다. `build/data_consolidation_apk.log`와 `build/data_consolidation_apk_assets.json`에 기록했다. release 빌드/실제 기기 확인은 하지 않았다.

## 콘텐츠 교체 실제 검증 — 2026-10-30

- Python `cognitive_health_data/tools/test_training_pack.py`: **5개 통과**. 300단위/ID·checksum·PNG·원본 규준·라이선스·정답·Net 도달 가능성·폐기 파일 부재 검증.
- `dart format lib test`: 57파일·변경 0. `flutter analyze --no-pub`: No issues found.
- `flutter test --reporter expanded`: **175개 통과, live HTTP 6개 건너뜀**. 로그 `build/training_flutter_test.log`(개발 산출물). 새 9유형 포함 모든 29유형 화면·기억/재인·자기 확인·격자/Net·중단/중복·기존 CDT/녹음/결과/가이드라인·추천/오답률 정책 회귀 포함.
- `flutter build apk --debug`: 성공. JDK native access와 SDK XML 버전 경고가 있었지만 빌드는 성공했다. Android 설정·패키지 의존성은 변경하지 않았다.
- APK ZIP 검사: 새 assets 65개(이미지 60), 합계 2,809,223바이트/압축 1,986,558바이트, 옛 datasets asset 0개. 전체 debug APK 175,342,151바이트. 변경 전 동일 APK를 확보하지 않아 정확한 증가량은 미측정.
- 삭제: 218파일·58,800,900바이트. [실행 기록](../../cognitive_health_data/curation/legacy_retirement.json). 자체 한국어/필요 과제 참조와 라이선스 보존.

**미실행:** 사용자 emulator/실기기, 한국 고령자 난이도·독립 한국어 검수, 실제 기기 성능, 팀 검사 풀과 중복 검사, live HTTP/실제 모델/유료 LLM. 실제 OpenAI 생성·인증·진단 요청은 하지 않았다. 수동 순서는 [콘텐츠 안내](../../cognitive_health_data/README.md)의 ‘사용자 기기 확인’을 따른다. 기존 flow/API 변경은 없으며 아래 ‘이번 문서 작업에서 테스트 미실행’ 문장은 이전 작업 이력이다.

## 일괄 선택 확정 — 2026-10-30

[00 결정표](../development_plan/00_DECISIONS.md)에 1A·2A·3B·4A·5A·6B·7A·8C를 모았다. 미정은 팀 모델 제공·검사 규칙·회상 응답 방식이다. 향후 검사 전 진입 차단, 홈 복귀 후 최근 결과/수준 유지, 종료 후 초기화, 로그인 없음, 앱 번들 300개와 새 renderer를 검증한다. 현재 목표는 발표/실기기 시연이고 실제 OpenAI 요청은 보류한다. 아래 과거의 홈 균형 진입·실호출 확인 절차는 최신 정책 적용 전 기록/재개 후 참고다. 이번에는 문서만 변경했고 앱 코드·테스트·기기 확인·외부 호출은 수행하지 않았다.

## DB 범위 확정 — 2026-10-30

사용자 선택 1: 콘텐츠만 저장한다. 개인 검사·가이드라인·활동 이력·개인 수준·익명 수행 통계는 DB/영구 캐시에 저장하지 않는다. 같은 프로세스의 회차 간 적응은 유지하고 완전 종료 후 초기화한다. 개인 기록용 계정/이력 조회/동기화 계획은 제외했다. [콘텐츠 DB 작업](../development_plan/07_DATA_AND_PERSISTENCE.md)에 반영했으며 공급 방식은 다음 결정이다. 이번에는 문서만 수정했고 DB 구현·앱/서버 테스트·기기 확인은 수행하지 않았다. 아래 과거의 영구 기록 제안보다 이 결정을 우선한다.

## 다영역·적응형 프로그램 확인 — 2026-10-23

구현: 결과별 구성/비중, 20유형 공통 실행, 쉬운 본 활동, 유형별 오답률 자동 난이도, 모름/건너뜀 분리, 시간 자율 응답, 반응 버튼 고정, 학습/회상, 회차 이력·요약. 사용자의 기존 버전 테스트 피드백을 반영해 별도 연습 문제와 수동 난이도 선택을 제거했다. 이번 수정의 사용자 emulator 확인은 미확인이다.

수동 확인:

1. emulator 연결 후 `flutter run --dart-define=ANALYSIS_MODE=mock` 실행. 홈의 인지 건강 프로그램은 일반 균형 구성, 검사 결과에서 진입하면 해당 데모 결과를 반영한 구성을 제공한다.
2. 약 15분 예상 회차에서 여러 영역과 보강 영역의 활동을 확인한다. 실제 15분이 지나도 강제 종료되지 않아야 한다.
3. 안내 후 ‘활동 시작’으로 바로 본 활동이 시작되고 별도 ‘연습 시작’과 ‘더 쉽게/조금 더 어렵게’ 버튼이 없는지 확인한다. 모름·건너뜀을 구분하고, 실제 정오 답변의 오답률에 따라 유형별 난이도가 자동 조절되는지 확인한다. 현재 수준의 서로 다른 유효 답변 최소 5개, 오답률 60% 이상이면 하향, 20% 이하인 관찰 창 2회 연속이면 승급한다. 답변 수가 부족하면 유지한다. 기억한 단어는 회상까지 유지하며 자동 변경도 다음 새 학습에 반영한다.
4. 일반 문제에서 수십 초 고민해도 자동 이동하지 않는지 확인한다. 반응 과제는 준비/단서/표적 출현 사이에 하단 버튼이 움직이지 않아야 한다. 주의·억제 무반응 판정 창은 12초다.
5. 프로그램의 단어 학습 후 중간 활동을 거쳐 회상하고 실제 간격을 확인한다. 완료 화면에서 정답/오답·모름·건너뜀·중단과 유형별 시작/다음 수준을 확인한다.
6. 새 회차는 새 ID로 시작하고 기존 유형별 수준은 이어지는지 확인한다. 앱을 완전히 종료하면 메모리 이력은 초기화된다. background/뒤로가기에서 중단한 문제는 새 시도로 재시작한다.
7. 큰 글씨와 작은 화면에서 단어·탑·반응 버튼을 확인한다. debug 전체 유형 진입과 일반 프로그램을 혼동하지 않는다.

Mock 변경 테스트: `assets/mock/screening_completed.json`의 recommendations를 `[]`로 비우고, 기존 evaluated 영역 level을 demo_example로 맞춘 뒤 language 또는 visuospatial 하나를 demo_practice_suggested로 설정한다. 상태/supporting_tasks는 보존하고 앱을 완전히 재실행해 새 검사를 진행한다. 미평가 영역의 level만 바꾸어도 보강 대상으로 승격되면 안 된다. 로컬 Mock/현재 FastAPI Mock은 이 fixture를 사용한다. UI 시나리오 선택을 일반 화면에 추가하지 않았다.

자동 검증 결과: 연습/수동 선택 제거 수정 후 `dart format lib test` 성공(51개 파일, 최종 변경 0), `flutter analyze` No issues found, `flutter test` 149개 통과·live HTTP 6개 건너뜀. live HTTP는 로컬 합성 fixture 서버와 TEST_API_BASE_URL이 없어 미실행이다. 유료 LLM 호출은 하지 않았다.

추가 시나리오는 `test/adaptive_program_test.dart`, 프로그램 화면 회귀는 `test/program_journey_test.dart`다. 20유형 전체를 공통 실행기로 별도 연습 없이 실행하고, 연습/수동 버튼 부재·오답률 20/40/60% 경계·답변 수 부족 시 유지·다음 문제 자동 변경·모름/건너뜀/중단 제외·느린 정답 보존을 검증했다. 다른 Mock 결과의 구성/비중 차이·미평가 균형 구성·회차 간 유형 순환·반응/무반응 조건·학습/회상·시간 추정·중단·늦은 응답도 포함한다. 반응 패널은 작은 화면/큰 글씨에서 실제 좌표가 유지되는지 확인했다. 기존 CDT PNG export·음성·검사 결과·가이드라인 흐름도 회귀 테스트에 포함된다.

Android/의존성/서버 계약 변경 없음. APK 빌드는 이번에 미실행이며 사용자 emulator/실기기 확인도 미확인이다. 새 외부 데이터셋 연결은 후속으로 두었고 삭제된 Progress·prompts는 복원하지 않았다.

## 원본 감사 반영 GUI 검증 — 2026-10-23

자동 검증: dart format 성공, flutter analyze 오류 없음, 전체 flutter test 129개 통과·live HTTP 6개 건너뜀. 원본 참조·정답 조건, 20유형 흐름/작은 화면, fake clock, 누락/오반응, 규칙 역전 확인, 중단과 초기화를 검증했다. 사용자 emulator 확인은 아직 미확인이다.

1. Android emulator 연결 후 `flutter run --dart-define=ANALYSIS_MODE=mock` 실행. 서버·API 키 불필요.
2. 인지 건강 프로그램 준비 화면에서 전체 20유형 또는 개별 테스트 선택. 탑 시작/목표 그림과 기둥 용량을 읽고 목표 배치까지 이동해 자동 완료되는지 확인.
3. 공간 단서는 실제 X 위치에 응답. Vigilance는 X에만, 연속 반응은 X를 제외한 글자에 응답. 무반응 정답은 응답 창 종료까지 기다린다.
4. 회전/거울상, 5×5 패턴 학습 완료 후 가림, Corsi 정순/역순, 순차 단어 학습·회상을 확인. Go/No-Go의 두 protocol과 후반 새 규칙 확인을 별도로 확인.
5. 시행/유형 결과와 전체20 완료 요약 확인. 기존 13활동에서는 도형 정답이 셀로 보이고 활동별 완료 결과가 표시되는지 확인.
6. 큰 글씨·작은 화면의 조작, 앱 전환·뒤로가기 중단, 새 회차 초기화 확인. DRM은 영어 연구 시연이며 한국어 검사로 해석하지 않는다.

Android/빌드 설정 변경이 없어 APK 빌드는 실행하지 않았다. 실제 기기 반응시간 정확도·원본 실행기 동등성·서버/LLM 연결은 이번 검증 대상이 아니다. 아래 GUI 기록은 수정 전 상태다.

## 퀴즈 GUI 미리보기 — 2026-10-22

변경: `lib/features/programs/preview/`의 자체 샘플/controller/screen, `lib/app/app.dart`의 debug 전용 진입점, `test/quiz_preview_test.dart`, README·로드맵·연결 문서. Flutter 3.47.5/Dart 3.13.4 프로젝트를 유지하고 의존성·Android·API 계약은 변경하지 않았다. GUI만 확인하며 연구용 시간 측정·정답 채점·적응형 난이도·데이터셋 연결은 후속이다.

수동 확인 순서(아직 미확인):

1. `flutter run --dart-define=ANALYSIS_MODE=mock`으로 디버그 앱을 실행한다. 서버·LLM 키는 필요 없다.
2. 홈 → `퀴즈 GUI 미리보기 (개발용)` → 원하는 유형 → `샘플 시작`으로 진입한다.
3. 회전/유추/색/지식 등은 선택지와 큰 글씨·스크롤을 확인한다. 공간 기억은 `다음 위치 보기` → `가리고 응답 시작` → 3곳 선택, 탑은 기둥 선택 → 목적 기둥 선택을 확인한다.
4. 회상/단어쌍/재인은 학습 내용을 가리고 응답한다. 단순/선택 반응·주의 과제는 `표적 자극 표시`로 전환한다. 억제 과제는 반응/무반응 두 조작을 확인한다. 자동 타이머나 정답 여부를 평가하는 화면은 아니다.
5. `다른 샘플`, `처음부터`, 뒤로가기, 앱 전환 후 중단/재시작, 키보드·가로 화면·시스템 큰 글씨를 확인한다. 문제가 있으면 유형/샘플 번호와 동작을 기록한다.
6. 기존 검사 시작과 인지 건강 프로그램의 13개 연속 활동이 별도로 유지되는지 확인한다.

자동 검증: 새 GUI 테스트 25개(21개 원본 참조 범위, 공간 순서/탑 상태, 20유형 두 샘플의 작은 화면/글씨 배율 1.6, 회상 입력 삭제/lifecycle, 홈 진입/복귀), format 성공·analyze No issues found. 전체 `flutter test`는 100개 통과·live HTTP 6개 건너뜀이다. 서버·실제 모델/LLM 테스트는 이번에 실행하지 않았다. 실제 사용자 확인이나 APK 빌드 완료로 간주하지 않는다.

## OpenAI 연결 확인 — 실제 호출/기기 미확인

자동 검증: 서버 40개, Flutter 기본 75개·HTTP 포함 81개 통과, format/analyze 성공. OpenAI provider는 합성 HTTP 응답으로 검증했고 실제 키/모델이 없어 유료 요청은 실행하지 않았다. 공식 [Structured Outputs 문서](https://developers.openai.com/api/docs/guides/structured-outputs)의 Responses text.format/json_schema를 사용한다. schema/ID/금지 표현 검사는 임상 또는 모든 의미적 오류의 검증을 대체하지 않는다.

1. backend README대로 서버 환경변수 3개를 설정하고 재시작한다. 앱은 별도 터미널에서 HTTP 모드로 완전히 재실행한다. 키는 Flutter나 채팅에 넣지 않는다.
2. health의 guideline_mode=openai를 확인하고 검사를 마친다. 검사 결과가 먼저 보이고 생성 상태가 갱신돼야 한다.
3. 성공 시 OpenAI 생성 가이드라인/입력 Mock 표기, 전체→영역→검사 설명, TMT-B/회상 미평가와 기존 프로그램 시작을 확인한다.
4. 키 누락/401/요청 제한/timeout 때도 검사 결과는 남고 가이드라인만 실패해야 한다. 재시도로 같은 job의 설명만 갱신하며 최초 포함 3회 제한이 적용된다.
5. 생성 중 중단/새 세션/서버 재시작 시 이전 결과가 섞이지 않는지 확인한다. 사용자 수동 항목은 실제 피드백 전까지 미확인이다.

## 최신 통합 흐름 수동 확인 — 미확인

1. 최신 앱을 완전히 재실행하고 검사를 마친다. 같은 결과 화면에서 검사 상태·미평가 영역·가이드라인/실패 안내를 읽을 수 있어야 한다.
2. 인지 건강 프로그램 시작!→시작!을 누르면 세부 영역 목록을 고르지 않고 13개 활동이 이어진다. 홈의 인지 건강 프로그램도 기본 회차로 이어진다.
3. 모양/색/유추/지식/기억/반응/집중 과제에 응답하고 다음 활동→오늘 활동 완료를 확인한다. 기억 단어 가리기·반응 조기 탭/시간초과도 확인한다.
4. 뒤로가기에서 계속/중단, background 중단, 새 회차 초기화, 큰 글씨·스크롤을 확인한다. 결과가 인지 총점이나 실제 개인 추천처럼 표시되면 안 된다.
5. HTTP 카탈로그 통신 실패는 오류/재시도로 남아야 한다. 원본 입력/회상문/응답을 로그나 서버에 보관하지 않는다.

5개 흐름 분석 오류 수정 자동 검증: format/analyze와 HTTP 포함 Flutter 70개 테스트 통과. 사용자 수동 확인은 미확인이다. 앱을 종료하고 최신 소스로 재실행한 뒤 학습 준비→CDT→그림 설명 녹음→SFT 녹음→TMT-B 준비→회상 준비→5종 결과를 확인한다. TMT-B·회상은 미평가, 전체는 일부 결과이며 가이드라인/프로그램 목록으로 이동할 수 있어야 한다. HTTP 모드는 FastAPI 서버 실행이 필요하고 통신 오류를 로컬 성공으로 바꾸지 않는다.

## 4단계 구현·확인 — 2026-10-16

FastAPI/UploadFile/Form/TestClient는 [공식 multipart 문서](https://fastapi.tiangolo.com/tutorial/request-forms-and-files/)와 [테스트 문서](https://fastapi.tiangolo.com/tutorial/testing/), 기존 Dio 5.11.1의 multipart/취소는 [공식 패키지](https://pub.dev/packages/dio)와 설치 소스를 확인했다. Android 예외는 [network security config](https://developer.android.com/privacy-and-security/security-config)를 기준으로 debug의 loopback/10.0.2.2에만 적용했다.

서버는 Python 3.14.8 전용 venv/잠금 패키지, 메모리 job·idempotency와 검증 후 원본 미보관 방식이다. DB·실제 모델/LLM·로그인·퀴즈 실행·배포 정책은 후속이다. HTTP와 실제 분석은 별개이며 모든 결과는 Mock이다. 실행·테스트·제한은 [backend 안내](../../backend/README.md), 일정은 [다음 개발 일정](../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md)를 따른다.

### 4단계 사용자 수동 확인 — 미확인

1. 서버를 PC 127.0.0.1:8000으로 실행하고 health를 확인한다. 기존 Android AVD를 켜고 HTTP dart-define을 지정해 앱을 완전히 재시작한다.
2. 홈 HTTP 표시, 전송 동의 전 시작 비활성화, 로컬 Mock에서는 전송이 없는지 확인한다. 개발 서버에는 본인의 비식별 데모 입력만 보낸다.
3. CDT 그리기·PNG 미리보기와 그림 설명/SFT 녹음·재생·재녹음·제출을 확인한다. 실제 마이크/기기 품질은 fake나 APK 빌드로 증명되지 않는다.
4. 정상 결과의 데모 배너와 미평가 영역, partial 유지, 첫 조회 오류 뒤 동일 job 재시도를 확인한다. 서버/연결 오류가 로컬 Mock 성공으로 바뀌지 않아야 한다.
5. 서버 메모리가 유지될 때는 기존 job으로 재조회한다. 서버 재시작으로 ID가 사라지면 새 검사를 시작한다. 실패 화면의 새 검사 시작도 확인한다.
6. 업로드/대기 중 뒤로가기·background·새 세션에서 중단·늦은 응답 차단과 세션 파일 정리를 확인한다. 임시 파일 확인은 아래 3단계 방법을 따른다.
7. 서버 카탈로그 로딩 실패/재시도와 연속 프로그램 시작→활동→완료를 확인한다. 현재 사용자 경로에는 영역별 목록/상세 선택이 없다.
8. 확인 날짜·기기/버전·통과/실패/미확인 항목만 기록한다. 원본 음성/그림/전사·비밀키는 로그/Git에 붙이지 않는다.

자동 검증은 PC loopback 합성 입력과 API 35 AVD의 health 200을 포함한다. AVD는 headless/no-audio로 통신만 확인했으며 앱 설치/사용자 화면/실제 녹음 검증은 하지 않았다. 잠금 Starlette TestClient/httpx deprecation 및 기존 Android SDK XML/native-access 경고는 성공한 테스트/빌드와 구분해 기록한다.


현재 수동 확인은 문서 상단의 **OpenAI·통합 흐름 항목**을 우선하고 HTTP·3단계 수집 항목을 보조로 사용한다. 초기 placeholder·시나리오 선택·분리된 목록 절차는 당시 이력이다. 검증 결과와 미실행 항목은 [Progress](../../Progress.md)를 따르며 문서 수정만으로 앱 검증이나 사용자 확인을 완료 처리하지 않는다.

## 세 모듈 연결 결정 — 2026-10-15

이하 내용은 해당 날짜의 구현 전 점검 이력이다. 현재 OpenAI/연속 활동 상태와 미확인 항목은 문서 상단과 Progress를 우선한다.

코드 점검과 후속 설계는 [06_MODULE_INTEGRATION.md](06_MODULE_INTEGRATION.md)에 기록했다. 검사 계획/분석 주입 경계는 재사용하고 실제 모드 파서·추천/버전 보존·프로그램 repository 주입·typed 콘텐츠/가이드라인을 해당 단계에서 보완한다. 모델/영역/추천과 LLM 설명을 분리하고 LLM 실패는 guideline=null + 기존 정적 안내로 처리하며 검사 결과는 유지한다.

이후 제공된 cognitive_health_data/references에서 원문·자극·source/라이선스 표기와 한국어 demo를 확인했다. 영어 원문의 한국어/내용 검수와 제품 사용 범위 확인, Flutter 실행은 남아 있다. provider/model 선택·LLM 전달 데이터·출력 schema·비용/timeout·보관 정책도 팀 확정 항목이다. 서버/LLM/Flutter 퀴즈를 구현하거나 호출하지 않았고 앱 테스트·기기 확인을 재실행하지 않았다.

### 제공 퀴즈 자료 확인 — 2026-10-15

원문을 read-only로 읽어 Analogy 9,672행/정답 범위 오류 0, Trivia 49,716행/검수 flag 26행/추가 중복 443행을 확인했다. Trivia flag의 정확 일치 문제 7행과 중복 보기 24행은 겹치며, 저장 보고서와 일치한다. UTF-8 실패 37줄은 기존 reader의 CP1252 fallback으로 읽었다. 541개 파일 SHA-256은 보존 manifest와 전부 일치했고 원본/보고서를 변경하거나 원격 자료를 다운로드하지 않았다.

domain index에서 PEBL 14종/jsPsych 5종의 자원 경로를 확인하고 한국어 demo 소스의 7개 유형/13 trial을 읽었다. 브라우저/PEBL/jsPsych/Flutter 실행·반응시간 정확도·정답 내용/한국어 원문 검수·배포 조건 검토는 미확인이다. 연결 포맷/alias/첫 대상은 [06 문서](06_MODULE_INTEGRATION.md)를 따르며 앱 실행 수동 확인은 구현 후 별도로 수행한다.

## 3단계 결정·검증 — 2026-10-09

실제 녹음과 재생 입력을 추가하고 분석은 결정적인 Mock으로 유지했다. PD/SFT의 데모 완료 우회를 제거했으며 TMT-B/회상은 계속 실행 차단한다. 기본 3개 검사 수는 그대로다. Android만 이번 입력 지원 범위다.

| 패키지 | 확인한 공식 근거와 사용 이유 |
|---|---|
| record 7.1.1 | [패키지 문서](https://pub.dev/packages/record), [AudioRecorder API](https://pub.dev/documentation/record/latest/record/AudioRecorder-class.html): WAV 지원, encoder 확인, start/stop/cancel/dispose, config 조정 보고와 recorder state를 adapter로 분리 |
| permission_handler 13.0.2 | [공식 문서](https://pub.dev/packages/permission_handler): 권한 요청·거부 상태·설정 이동. 설치된 Android adapter 소스에서 compileSdk 37을 확인 |
| path_provider 2.1.6 | [공식 문서](https://pub.dev/packages/path_provider): 앱 전용 temporary directory. 외부 저장소 권한을 요청하지 않음 |
| audioplayers 6.8.1 | [AudioPlayer API](https://pub.dev/documentation/audioplayers/latest/audioplayers/AudioPlayer-class.html): DeviceFileSource 재생/정지·완료·dispose. 민감한 source 경로가 출력되지 않도록 Dart AudioLogger를 비활성화 |

Android의 영구 거부 표시는 plugin/OS가 제공하는 상태 범위 안에서 처리한다. [권한 구현의 제한과 수정 근거](https://github.com/Baseflow/flutter-permission-handler/blob/main/ANDROID_PERMANENTLY_DENIED_FIX_GUIDE.md)를 확인했으며 사용자가 설정에서 권한을 변경하면 복귀 시 재확인한다. 설정 이동으로 앱이 paused/hidden이 되면 기존 세션을 중단하므로 새 검사를 시작한다. 권한 대화상자의 inactive만 세션 중단에서 제외한다. 상태를 지원하지 않는 환경은 unsupported로 표시한다. 실제 OEM/권한 대화상자 동작은 fake로 증명하지 않는다.

WAV는 header로 PCM16·sample rate·channels·재생 duration을 검증할 수 있어 로컬 데모 형식으로 선택했다. 16000 Hz mono는 요청 설정이지 승인된 서버 입력이 아니다. 요청값/recorder 보고값/header 확인값과 verification을 분리한다. 보고 없는 값은 null이며 실제 duration은 data frames로 계산한다. 상세 로컬 기준과 최대+2초 여유는 API 문서에 기록했다. 무음/정상 발화/임상 품질은 평가하지 않는다.

PD 수동 정지 + 최대 120초는 자원 제한, SFT 30초/동물 범주는 demo protocol이다. 둘 다 설정 가능하며 임상 threshold를 만들지 않았다. 자체 코드 공원 장면을 쓰고 원본 검사 그림을 복사하지 않았다.

제출 전 파일은 collector, 제출 후 파일은 session이 소유한다. 성공한 다음 화면 이동과 collector 종료는 제출 파일을 삭제하지 않는다. 새 attempt/세션 종료·취소·dispose에서 소유한 파일을 삭제한다. 강제 종료나 삭제 실패 후 잔여 cache는 다음 오디오 초기화에서 정리하며 즉시 삭제를 보장하지 않는다. 원본 audio·전사·그림·file path 예외를 앱 로그/Git에 넣지 않는다.

자동 검증: format 성공, analyze No issues found, 테스트 54개 통과. 실제 녹음 대신 fake recorder/player/file store/monotonic clock을 사용했고 WAV parser는 합성 PCM 파일을 검증했다. CDT PNG와 전체 결과 흐름 회귀를 포함한다. debug APK 성공. 첫 SDK 36 빌드는 권한 plugin 요구와 불일치해 실패했고 설치된 SDK 37로 compileSdk를 맞춰 해결했다. native 빌드의 CMake 3.22.1은 Gradle이 자동 설치했다.

### 3단계 사용자 수동 확인 — 모두 미확인

2026-10-09에 emulator-5554(API 35)와 SM A256N(API 36) 연결을 조회했다. 이후 현재 연결 상태는 flutter devices로 다시 확인한다. 설치·마이크·스피커·OEM lifecycle 수동 확인은 하지 않았다. 새 플러그인은 hot reload 대신 앱을 완전히 재시작한다.

```powershell
flutter pub get
flutter devices
flutter run -d emulator-5554
# 실기기는 flutter devices에 나온 Android ID로 바꿔 실행한다.
```

1. CDT 그림 제출·PNG 미리보기와 1/3→2/3 진행을 확인한다.
2. 그림 설명의 자체 데모 공원 장면, stimulus/protocol/최대 시간 안내를 확인한다. 녹음 시작에서 마이크 권한을 거부해 녹음이 시작되지 않는지 본다. 재요청/설정 제한 안내와 설정 복귀 허용을 별도 확인한다.
3. 개발용으로 본인의 짧은 발화를 녹음한 뒤 정지→파일 검증→녹음 확인을 누른다. 실제 목소리가 재생되는지, 재생 정지/완료 후 제출 버튼이 동작하는지 확인한다. 파일 유효 메시지는 실제 목소리 수집 증명이 아니다.
4. 재생 중 재녹음으로 새 시도가 시작되는지, 이전 파일이 정리되는지 확인한다. 재녹음 후 제출하면 SFT 3/3으로 이동하며 제출된 PD 파일은 세션 동안 남아야 한다.
5. SFT 데모 동물 범주/30초 카운트다운을 확인하고 시간 종료 때 정지가 한 번만 이루어지는지 본다. 녹음 확인→제출 전에는 결과로 자동 이동하지 않아야 한다.
6. PD 최대 시간 도달, 녹음 중 화면 잠금/앱 전환/전화·권한 revoke/뒤로가기에서 중단을 확인한다. 녹음 시작·정지 중 이탈해도 늦은 응답으로 완료되지 않아야 한다. 권한 대화상자 inactive는 세션 중단으로 오인하지 않아야 한다.
7. 결과의 데모 배너, 지연 회상·속도·주의 미평가, partial/error 재시도·가이드라인·프로그램 목록을 확인한다. 새 세션과 홈으로 나가기에서 이전 음성 파일 cleanup을 확인한다.
8. 파일 형식 확인은 debugger의 current audio capture 또는 TaskAttempt.audioInput.file.facts/toJson()으로 requested/recorder_reported/file_verified·byteLength·session 시각을 비교한다. 경로는 metadata/로그에 없으므로 파일 참조는 debugger에서만 확인한다.
9. PC 재생이 필요하면 Android Studio의 [Device Explorer](https://developer.android.com/studio/debug/device-file-explorer)에서 이 앱 cache/mallang_audio_v1/run_*/audio_*.wav를 찾는다. 본인의 비식별 개발 데모만 저장소 밖 임시 위치로 복사해 확인하고 삭제한다. 사용자 데이터나 원본을 Git/이슈/로그에 붙이지 않는다. 앱 내 재생은 기본 확인 경로다.

남은 협의: 서버 codec·시간·크기 규칙, 실제 speech 품질 판정, 한국어/자체 자극 모델 유효성, 기기별 sample rate·mic route·전화 처리·재생 음량. 배포 보관/동의/삭제 정책과 release signing도 후속 범위다.

### 수동 확인 결과 기록

확인 후 날짜·기기/Android·앱 commit 또는 빌드 버전·확인 항목·통과/실패/미확인·재현 동작을 텍스트로 남긴다. 일부 통과로 전체를 완료 처리하지 않는다. 원본 녹음·그림·전사문은 기록에 첨부하지 않는다. [개발 계획의 작업/오류 보고 방법](../development_plan/README.md)에 따라 해당 작업 번호와 정제한 로그를 함께 전달한다. 피드백이 없으면 수동 확인은 미확인으로 유지한다.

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
