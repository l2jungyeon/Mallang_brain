# 04. 개발 단계와 완료 조건

## TMT-B 사용자 선택 조기 종료 — 2026-11-29

- [x] 본 검사에서 순서 실수가 다섯 번 이상이면 조기 종료를 제안한다. 확인창에서 계속 진행하거나 닫으면 기존 시간과 연결 상태가 이어진다. 제한에 먼저 도달하면 기존 시간 초과로 처리한다.
- [x] 조기 종료 시 실제 시간과 오류 수를 보존하고 Q5 시간 점수 300초를 적용한다. 완료하지 않은 검사를 시간 상한으로 점수화하는 Look AHEAD 방식을 참고했다. 앱은 오류 횟수 도달 후 사용자 선택을 받으며, 앱의 터치·단어 과제는 ADNI 모델 개발에 사용된 검사와 다르다. 조기 종료 Q5는 참고용으로 표시하고 영역·MCI 종합 근거에서 제외한다. [Look AHEAD 검사 지침](https://repository.niddk.nih.gov/public/study_document/Look_AHEAD_V9/Documents/MOP/Chapter_33b_Cognitive_Testing_07-01-2019.pdf)
- [x] Flutter 전체 257개 통과(조건부 11개 건너뜀). 관련 백엔드 165개 통과. 합성 입력, 기존 Q5 어댑터, Mock 설명, 가짜 Bedrock 클라이언트로 검증했다.
- [ ] 공용 8031의 Flutter 웹과 백엔드를 함께 반영하고 포트 전달 브라우저에서 동작을 확인한다.

## 회상 검사 상세 설명 — 2026-11-25

- [x] 전송에 동의한 HTTP 검사에서 즉시·지연 답변을 선택 필드 `metadata.recall_detail`로 보낸다. Flutter는 기존 Q5 수치를 계산하고 업로드 확인 뒤 회상 원문 참조를 해제한다.
- [x] FastAPI는 프로토콜의 제시 목록으로 단계별 정답·목록 외 응답·반복 응답과 두 단계 사이의 단어 변화를 계산한다. 앱 수치와 불일치하면 상세를 생략한다. Claude에는 검증된 단어와 집계만 전달하고 기존 검사별 메모에 설명을 표시한다.
- [x] FastAPI 161개, Flutter 223개 통과(기본 실행 조건으로 10개 건너뜀), 별도 Flutter HTTP 회귀 3개 통과. 8040 개인 미리보기에서 웹 자산과 Flutter→HTTP→FakeProvider 회상 메모를 확인했다. Q5 배포 파일 세 개의 SHA-256이 작업 전과 일치한다.
- [ ] 브라우저 수동 확인과 공용 8031 배포. 8040 미리보기에서는 즉시 회상에 `우산 사과 우산 포도`, 지연 회상에 `사과 기차`를 입력하고 결과의 검사별 메모를 확인한다.

## 선 잇기·회상 결과 문구 — 2026-11-25

- [x] 종합 카드에 선별 참고 안내를 표시하고, ‘어떻게 정했나요?’에서 추가 확인 권고의 근거와 앱·학습 검사 절차의 차이를 확인할 수 있게 했다.
- [x] 8040 FakeProvider는 서버가 확인한 단어를 자연스러운 문장으로 설명한다. 빈 묶음, 반복, 목록 외 응답을 검증했고 Bedrock 작성 지침도 갱신했다.
- [x] FastAPI 169개, Flutter 224개(조건부 11개 건너뜀), 8040 연결 Flutter 테스트 3개와 별도 합성 HTTP 검증이 통과했다. 8040 웹 번들을 갱신했고 모델 배포 파일 3개의 SHA-256이 일치한다.
- [ ] 브라우저 수동 확인과 실제 Bedrock 응답 확인.

## 선 잇기·단어 회상 결과 화면 통일 — 2026-11-25

- [x] Q5 통합 추론에 성공하고 두 검사 측정값이 있을 때 기존 성공 배지를 표시한다. 부분 측정, 비활성화, 결과 없음, 데이터 부족, 실패와 건너뜀을 구분한다.
- [x] 사용자용 검사 이름을 ‘단어 회상’으로 맞췄다. 종합 결과에는 선 잇기와 단어 회상 측정값을 각 열에 표시하고 좁은 화면에서는 두 그룹을 세로로 배치한다.
- [x] Flutter 정적 분석, Flutter 233개(조건부 11개 건너뜀), Q5 백엔드 38개 및 8031 실제 분석기·Mock 가이드라인 합성 HTTP 테스트 1개가 통과했다.
- [x] 동일 출처와 Mock 미리보기 옵션을 적용해 8031 정적 웹 번들을 교체했다. 기존 FastAPI 프로세스가 새 파일을 제공하는 것을 확인했다.
- [x] 8031 Chromium에서 합성 입력으로 전체 6단계·실제 CDT/음성/Q5·Mock 설명·동일 출처를 검증했다. 320px 화면에서는 건너뜀, 실제 측정값 0, 브라우저에서 주입한 Q5 실패 표시를 확인했다.

## 분석 오류별 안내·복구 개선 — 2026-11-08

- [x] HTTP status/오류 코드를 원본 없는 9개 안전한 분석 실패 상태로 변환하고 한국어 안내를 표시했다. 세션 만료·입력/결과 불일치·최종 실패는 새 검사, 연결/대기시간 초과·일시 오류는 명시적 재시도로 구분했다.
- [x] controller에서도 재시도 가능 여부를 검사한다. 기존 입력·job/제출 키 유지, 새 검사/취소 초기화, 이전 세션의 늦은 오류 무시와 이전 완료 결과 보존을 검증했다.
- [x] `dart format lib test` 65파일, `flutter analyze --no-pub` No issues found, 전체 Flutter **193개 통과·7개 건너뜀**(신규 12개 포함). 별도 로컬 Mock live HTTP **6개 통과**, 서버 합성 테스트 **73개 통과**.
- [x] 최종 `flutter build apk --debug --no-pub` 성공. Gradle/JVM native-access·SDK XML 형식 경고는 남아 있으나 빌드 종료 코드 0. 의존성/프로젝트 재생성·Android 설정 수정은 이번 작업에 포함하지 않았다.
- [x] [Progress 자료](../progress/2026-11-08_ANALYSIS_RECOVERY.md)에 발표용 5장 구성·합성 화면 3개·변경 파일/검증·수동 시연 순서를 기록했다.
- [ ] Android emulator/실기기 수동 확인: 연결 기기 없음. 기존 자동 E2E runner/장애 harness는 미구현이며 실제 기기 E2E 완료로 기록하지 않는다. 기존 5·7단계 실제 모델·TMT/회상 완료 체크는 유지한다.

## Use case·E2E·소프트웨어 공학 적용 — 2026-11-07 · 문서 작업

- [x] [Use case](10_USE_CASES.md) 10개·BDD 인수 조건 10개, [E2E 계획](11_E2E_TEST_PLAN.md) 18개를 작성하고 기존 기능/계약 테스트와 연결했다.
- [x] [공학 산출물](12_SOFTWARE_ENGINEERING.md)에 요구사항 추적 16개·상태 전이·의사결정표·경계값·6개 pairwise 구성·위험 분석·기존 결정 ADR·변경 영향·준비/완료 기준을 적용했다.
- [x] 변경 문서 10개의 로컬 링크 188개·UTF-8·표 열 수·코드 fence, RQ/UC/AC/E2E/PAIR/RISK/ADR ID 고유성·교차 참조, 6행의 pairwise 값 조합 40개 커버리지, `git diff --check`를 확인했다.
- 실제 앱/서버 기능·자동 E2E runner/harness·CI를 구현하거나 앱/기기 검증을 새로 실행한 작업은 아니다. 기존 구현 단계 체크는 유지한다.

## 테스트 계획 보강 — 2026-11-07 · 문서 작업

- [x] [테스트 계획](09_TEST_PLAN.md)에 기존 suite 근거·부족한 조건·검사/HTTP/결과/설명/콘텐츠/추천/난이도/개인 데이터의 기대 결과, 기기 시나리오·명령·주차별 검증·실행 결과 양식을 작성했다.
- [x] 현재 3종 실제 입력·미평가(D3)와 신규 5종 입력(D5), 팀 모델(M)을 구분하고 건너뜀/대기·실기기 미확인·콘텐츠 사람 검수를 통과와 분리했다. 현재 미구현 콘텐츠 DB를 시연 필수 검증으로 읽을 수 있는 항목을 파일/번들 검증으로 수정했다.
- [x] 변경 문서 7개의 로컬 링크 140개·기존 파일 참조·UTF-8, 기능/계약 32개와 수동 10개 사례 ID의 고유성, `git diff --check`를 확인했다.
- 앱/서버 코드·자동 테스트·CI 구현, suite 실행·APK·실기기 확인은 이번 문서 작업에 포함하지 않았다. 문서만으로 기존 구현 단계의 완료 체크를 바꾸지 않는다.

## 다음 개발 일정 작성 — 2026-11-07 · 문서 작업

- [x] `project_resources/`의 요구사항·확정 사항·개발 계획·기존 검증 기록과 현재 검사/서버/앱 상태·콘텐츠 manifest를 대조했다.
- [x] [다음 개발 일정](../development_plan/09_NEXT_DEVELOPMENT_SCHEDULE.md)에 개발자 1명·11/09~12/04의 4주 추정, 주차별 산출물·완료 조건, 검사 규칙·회상 응답·모델/기기 대기 시 조정 기준을 작성했다.
- [x] 종합 계획·일정 안내·루트 README에서 이미 구현된 UI·300개 콘텐츠를 선행 신규 작업으로 잡은 설명을 갱신했다. 다음 구현은 TMT-B·지연 회상 입력이며 실제 모델은 자료 확인 후 별도 일정이다.
- [x] 변경 문서 5개의 로컬 링크 누락 없음, 일정의 월~금 4주·20작업일 계산과 `git diff --check`를 확인했다.
- 앱/서버 기능·의존성·Android 설정은 이번 문서 작업에서 변경하지 않았다. 기존 Android 개발 네트워크 설정의 사용자 변경은 보존했다. format/analyze/test·APK·emulator/실기기 확인은 문서 변경으로 재실행하지 않았으며 기존 구현 단계의 완료 체크는 바꾸지 않았다. 실제 LLM 요청은 계속 보류한다.

## 퀴즈 검토 GitHub Pages 배포 준비 — 2026-11-01

- [x] 로컬/저장소 하위 경로에 공통으로 동작하는 화면·JSON·이미지 경로.
- [x] 공개 파일 허용 목록 기반 정적 파일 생성(70개), 출처·라이선스 보존, 오래된 앱 표본 배포 차단.
- [x] main 관련 변경/수동 실행용 GitHub Actions build→deploy 설정. 저장소 전체 대신 생성한 공개 파일만 업로드.
- [x] Python 13개·`/Mallang_brain/` 경로 Chrome 648확인 통과. 기존 300항목·29유형과 개인 브라우저 메모 유지.
- [ ] GitHub Settings→Pages 활성화, commit/push 후 원격 Actions 성공·공개 URL 접속: 미실행.
- [ ] 다른 기기/브라우저 사용자 수동 확인: 미확인. 앱/Android/의존성 변경 없어 Flutter 검사/APK 재실행 없음.

[배포 순서·별도 공개 저장소 옵션](../../cognitive_health_data/README.md#github-pages로-공유하기). 기존 주차 Progress 변경은 보존하고 이번 배포 준비에서 수정하지 않았다.

## 개발자용 퀴즈 내용 웹 검토 — 2026-11-01

- [x] 카탈로그 300개 전체·기존 생성형 11유형/29활동에 대한 로컬 웹 조회. 영역/유형/구분/검색 필터·이전/다음·정답·실제 PNG·학습 가리기·격자/Net/탑 조작.
- [x] 실제 Flutter 콘텐츠 repository에서 예시 추출. 재작성한 웹 문제 은행을 만들지 않음. QA/고정/학습과 생성형 표본을 구분하고 미지원 수준·영역 표기 차이 표시.
- [x] 읽기 전용 loopback 서버·경로 허용 목록·외부 API 미사용, 개발자 메모는 브라우저 저장/JSON 내보내기. 생성 코드/카탈로그 버전이 다른 검토 데이터와 메모 불러오기 차단.
- [x] 추출 테스트 1개·Python 9개·Chrome 648확인 통과. format(61파일)·analyze 성공. 전체 Flutter 181개 통과·7개 건너뜀(live HTTP 6개+추출 전용 1개).
- [ ] 사용자 브라우저 수동 확인: 실행 → 영역/유형 선택 → 그림/학습/정답 확인 → 수정 필요 메모 → JSON 내려받기.

[실행과 범위](../../cognitive_health_data/README.md). 실제 앱 타이밍/녹음/모바일 UI 검증과 구분한다. 앱/Android/의존성 변경이 없어 APK 빌드는 이번 범위에서 실행하지 않았다.

## 개발 계획 01 · UI 통일과 검사 선행 — 2026-10-30

- [x] `lib/app/design.dart`의 보라색 공통 테마·카드·버튼·배지·동적 진행을 홈/검사/결과·가이드라인/프로그램·퀴즈/완료 화면에 적용.
- [x] `lib/app/app_session.dart`와 app 흐름 연결: 프로그램 전 검사 안내, 최근 완료/부분 결과와 유형별 수준 재사용, 새 검사 취소 시 이전 결과 유지, 앱 재실행 시 초기화. 원본 그림·음성은 검사 세션에서 정리.
- [x] 320×640·글자 2배에서 검사/부분 결과/조작 및 긴 제목 전체 표시, 새 테마로 29유형·반응 패널 위치와 기존 CDT/음성·HTTP 동의·실패/가이드라인/프로그램 회귀 확인.
- [x] `dart format lib test` 60파일, `flutter analyze` No issues found, `flutter test` **181개 통과·live HTTP 6개 건너뜀**. Flutter 3.47.5 / Dart 3.13.4 기존 SDK 사용.
- [x] 최종 소스의 `flutter build apk --debug --no-pub` 성공. `build/app/outputs/flutter-apk/app-debug.apk`. 기존 Gradle/JVM native-access 경고가 있었고 빌드는 성공. Android 설정/플러그인 변경 없음.
- [x] 합성 데이터 기반 [홈](../../build/ui_preview/home.png)·[결과](../../build/ui_preview/result.png)·[프로그램](../../build/ui_preview/program.png) 예시 생성 및 시각 확인. 기기 캡처가 아니며 로컬 한국어 글꼴은 테스트에서만 사용.
- [ ] 사용자 emulator/실기기 확인: **미확인**. 실제 글꼴·대비·터치·마이크·글자 확대·반응 자극·앱 배경 전환을 확인해야 한다.

구현 파일: `lib/app/{app,app_session,design}.dart`, screening의 CDT/audio view, `program_journey_screen.dart`, `preview/quiz_preview_screen.dart`, `test/ui_redesign_test.dart`와 기존 화면/동의 테스트. 자극색·정답·protocol·반응시간 측정·HTTP/LLM/난이도 정책은 유지했다. 분리 캐릭터 asset은 추가하지 않았고 기존 Material 아이콘을 사용했다. TMT-B/회상 실제 입력·실제 모델·실제 OpenAI는 후속/보류다. [완료 조건과 사용자 확인 순서](../development_plan/01_UI_REDESIGN.md).

이하 같은 날짜의 항목은 이전 콘텐츠/폴더 통합 작업 기록이다. 해당 작업에서 ‘UI 미구현’으로 남긴 기록은 위 최신 구현과 구분한다.

## 인지 건강 데이터 폴더 통합 — 2026-10-30

- [x] `cognitive_health_data/{bundled,curation,references,tools,raw}`로 데이터/도구를 통합하고 이동 직후 597파일의 바이트 일치 확인.
- [x] 이미지·원본 과제·라이선스·선별 설정·폐기 이력 571파일은 경로 재생성 이후에도 내용 동일함을 SHA256으로 확인.
- [x] Flutter 자산·카탈로그·생성 코드·인덱스·테스트·문서 링크 수정. raw는 Git 제외, bundled만 앱 등록.
- [x] Python 5개·Flutter 175개 통과(live HTTP 6개 건너뜀), format(57파일)·analyze 성공.
- [x] 새 경로로 debug APK 빌드 성공. 앱용 파일 65개/PNG 60개 포함, raw·references·curation·tools·옛 asset 경로 미포함 확인.
- [ ] 사용자 emulator 확인. 앱 완전 재실행 → 그림 활동 → 검사 결과/가이드라인 → 프로그램 흐름 확인.

문항 수·정답·추천/난이도 정책은 유지했다. [폴더 안내](../../cognitive_health_data/README.md).

## 새 자료 선별·활동 연결 — 2026-10-30

- [x] 연구 문서 검토·공개 원본 확인·수정/재배포 가능한 자료 선별. 연구 원문 보존.
- [x] 300개 단위 연결: 고정 132·학습 세트 72·생성 QA 96. MultiPic 60개 개념·이야기 3작품·자체 생성 규칙 사용. 원본 수치와 앱 난이도 분리.
- [x] 새 9유형 → 기존 포함 29유형. 실제 그림·자기 확인·문장/범주·수동 이야기 학습·격자/Net·전환/탐색 입력 구현.
- [x] 기존 필요한 자체 한국어 문제·비언어 규칙/라이선스 유지. 영문 전체 은행·중복 assets/도구 218파일·58,800,900바이트 폐기.
- [x] Python 5개·Flutter 175개 통과(live HTTP 6개 제외), format/analyze 성공. debug APK 성공, 60 PNG 포함·옛 datasets asset 미포함 확인.
- [ ] 사용자 emulator/실기기·한국 고령자 표현/수준 파일럿·팀 검사 풀과 개념 중복 확인.
- [ ] 실제 기기 시작/전환 성능과 같은 설정의 변경 전후 APK 증가량 측정. 미반입 후보(KRD/권리 미확인 자료)는 필요시 후속.

[콘텐츠 구성·출처·실제 검증·수동 확인](../../cognitive_health_data/README.md). 이 절 이후의 ‘데이터 탐색 중/20유형/원문 변환 파일 존재’는 이전 시점 이력이다. 실제 모델·LLM 성공·DB·UI 개편·검사 전 진입 제한을 이번에 완료 처리하지 않는다.

## 최신 남은 작업 계획 — 2026-10-30

[development_plan/](../development_plan/README.md)에서 UI·검사 입력·실제 모델/HTTP·LLM·선별 콘텐츠·추천/난이도·DB·통합/release를 작업별로 관리한다. 해당 폴더의 01~08은 새로운 관리 번호이며 아래 기존 1~7단계 번호와 이력은 유지한다.

사용자 일괄 선택은 [00 확정표](../development_plan/00_DECISIONS.md)를 따른다. 콘텐츠 앱 번들·파일/도구 관리·검사 선행·최근 결과/난이도 재사용·로그인 없음·필요한 새 유형 추가·발표/실기기 시연 목표·실제 OpenAI 호출 보류로 확정했다. 이전 구현 이력과 새 정책의 미구현 부분을 구분한다.

- [x] 현재 구현/외부 의존 구분, 작업별 범위·착수 조건·완료 조건·검증 방법 문서화.
- [x] 현재 비어 있는 기존 프롬프트 폴더를 대체할 개발 계획과 문서 안내 정리.
- [ ] UI 공통 디자인 적용과 사용자 기기 확인.
- [ ] TMT-B·지연 회상 실제 입력, 팀 모델 adapter·실제 분석 결과 계약 확장.
- [ ] 가이드라인 합성/고정 데모·실제 결과용 계약 검증. 실제 OpenAI 생성/인증/진단 호출은 사용자 재개 전까지 보류하며 현재 시연 완료의 필수 조건이 아님.
- [ ] 기존 적합 콘텐츠 유지/부적합 제외, 새 자료에서 우선 300개 선별·연결, 추천/자동 난이도 검증.
- [x] DB 범위를 콘텐츠만 저장으로 확정. 개인 이력·개인 수준·익명 수행 통계의 영구 저장 제외.
- [ ] 파일/도구 관리·앱 번들 300개·개인 상태 실행 중 유지/종료 후 초기화·검사 선행·통합/실기기 시연 확인. 콘텐츠 DB 제품/시점은 미정이고 외부 운영 배포는 후속.

최신 콘텐츠 범위는 전체 원문 번역/연결이 아니라 선별 300개다. 아래 과거의 ‘전체 데이터셋 연결’ 표현을 현재 필수 완료 조건으로 사용하지 않는다. 이번 작업은 문서만 변경했고 앱·서버 테스트, 유료 LLM 호출, emulator 확인은 재실행하지 않았다.

## 6단계 다영역·적응형 프로그램 통합 — 2026-10-23

- [x] 결과·LLM 설명 다음에 하나의 프로그램 시작→활동 안내→본 활동→완료 흐름 연결. 최신 요청에 따라 별도 연습 단계를 제거.
- [x] 20유형 공통 실행기/생성 콘텐츠·기존 한국어 문항 재사용. 일반 화면은 유형 선택 없이 회차 구성, 개발 전체 유형 진입은 debug만 표시.
- [x] 성공한 supporting task와 평가된 보강 영역 기준 구성 변경, 미평가/결과 없음의 균형 구성.
- [x] 예상 약 900초 계획과 유형 다양성/회차별 순환. 실제 15분 강제 종료 없음. 개인 수행 시간이 길면 다음 회차의 문제 수를 조절.
- [x] 쉬운 시작과 유형별 오답률 기반 자동 난이도. 수동 난이도 선택 제거, 유효 답변이 부족하면 유지. 실제 자극/문제 부담 변경, 미지원 상위 수준은 제한.
- [x] 일반 문제 시간 초과 제거, 모름/건너뜀/시간 초과/중단 분리. 반응 패널 위치 고정과 실제 표시 기준 시간 측정.
- [x] 프로그램 기억 학습→중간 활동→회상, 실제 지연 및 선행 학습 검증. 선별검사의 TMT/지연 회상 수집기 구현과 별개.
- [x] 메모리 이력 repository와 추가 콘텐츠 repository 경계, 수행 결과 화면.
- [ ] 사용자 emulator/실기기 확인, 한국어 콘텐츠·수준별 난이도 검수.
- [ ] 선별 콘텐츠 연결, 콘텐츠 DB, 실제 모델 결과 매핑 검증. 개인 기록은 메모리로만 유지하며 범위는 상단 최신 계획을 따른다.

자동 검증: 연습/수동 난이도 제거와 오답률 자동 조절 수정 후 format 성공(51개 파일), analyze 오류 없음, 전체 Flutter 테스트 149개 통과·live HTTP 6개 건너뜀. 이번 수정의 사용자 수동 확인·APK 빌드·유료 LLM 호출은 미실행이다. 상세 결과와 실행 방법은 [최신 검증](05_DECISIONS_AND_CHECKS.md)을 따른다. 아래 이전 GUI/13활동 기록보다 이 절이 우선한다.

## 6단계 GUI 감사 반영 — 2026-10-23

- [x] 20유형별 원본 핵심 규칙을 반영한 짧은 시연, 자동 자극 진행과 시행/유형 결과.
- [x] Tower 목표/용량/완료, 공간 단서 6조건, Vigilance X 탐지, PCPT X 제외, 순차 기억·5×5 회전·거울상·Go/No-Go protocol 분리.
- [x] 기존 13활동 도형 정답을 실제 셀로 렌더링하고 회차별 결과 제공.
- [x] format/analyze 성공, 전체 Flutter 테스트 129개 통과·live HTTP 6개 건너뜀.
- [ ] 사용자 emulator 확인, 원 런타임 동등성 및 기기 반응시간 검증.
- [ ] 전체 데이터셋 연결, 검증된 적응형 난이도/추천.

현재 짧은 GUI 시연을 전체 인지 건강 프로그램 완료로 간주하지 않는다. 아래 2026-10-22 기록은 수정 전 상태이며 현재 규칙은 [연결 설계](06_MODULE_INTEGRATION.md)의 최신 절을 따른다.

## 6단계 선행 GUI 점검 — 2026-10-22

범위는 전체 데이터 연결 전 자체 샘플로 화면/입력 틀을 확인하는 것이다. 기존 검사·13개 연속 활동과 분리한 디버그 홈 진입점을 제공한다. 원본 소스 19종 + 고정 문항형 2종의 21개 참조를 20개 화면(Go/No-Go 공통)으로 다룬다. 입체/행렬 회전, Corsi, 탑, 색 간섭, 억제/규칙/화살표, 유추/단어/지식, 회상/단어쌍/재인, 단순/선택 반응·부호·지속주의·감시·공간 단서의 GUI를 제공한다.

- [x] 자체 fixture/출처 참조와 controller/renderer 분리, 목록→안내→자극/응답→조작 확인→초기화/다른 샘플.
- [x] 원본 문항·모델·서버·저장 없이 실행. 수동 단계 전환, 중복 완료 방지·새 샘플 초기화·background 중단.
- [x] format/analyze, 전체 Flutter 테스트 검증. 상세 결과는 검증 체크리스트의 GUI 절 참고.
- [ ] 사용자 emulator/실기기 GUI 확인 및 수정 피드백.
- [ ] 원본 데이터 연결·정답 채점·실제 시간 제어·활동별 난이도와 추천 연결.

이 점검을 19종 원본 과제의 완전 구현 또는 검증된 인지훈련 완료로 기록하지 않는다. DRM은 허위 기억 유도 자극 없이 중립적인 재인 틀만 제공한다. Android 설정/의존성은 변경하지 않아 이번 APK 빌드는 미실행이다. 아래 단계 번호와 과거 이력은 유지한다.

5개 화면 흐름 오류 수정: demoOnly 계획의 명시적인 placeholder 허용 정책과 실제 입력만 전달하는 분석 adapter를 추가했다. 학습→CDT→그림 설명→SFT→TMT-B 준비→회상 준비의 6단계를 진행하고 결과는 5종으로 표시한다. TMT-B·회상의 실제 수집·분석 capability는 여전히 미구현이며 미평가다. 2.5단계 구조 준비나 준비 화면을 7단계 실제 입력 완료로 간주하지 않는다. 사용자 수동 확인은 미확인이다.

최신 상태 · 2026-10-16: 4단계 HTTP, 5단계 중 Mock 기반 OpenAI 설명, 6단계 연속 데모 활동을 구현했다. 채팅 요청으로 결과·가이드라인을 통합하고 개발 시나리오 UI를 제거했다. 5단계 실제 선별 모델, 7단계 TMT-B/회상 실제 입력, OpenAI 실제 호출/사용자 기기 확인은 미완료다. 최신 검증은 Progress를 따르며 아래 날짜별 과거 기록을 현재 상태로 간주하지 않는다.

현재 상태 (2026-10-09): 1·2·2.5단계 구조를 유지하며 3단계 실제 녹음·재생 입력을 구현했다. 입력은 실제 수집하고 분석은 Mock이다. 5개 검사 구조 준비와 실제 수행은 별개이며 TMT-B/회상은 미구현이다. 실제 마이크·기기 수동 확인은 대기 중이며 4단계 이후는 구현하지 않았다.

2026-10-14 문서 정리에서 루트 코드를 다시 대조했으며 단계 상태는 같다. 앱 자동 검증은 재실행하지 않았다. 아래 1·2·2.5단계 placeholder·APK 설명은 각 단계 당시 기록이다. 당시 확인은 3단계 체크리스트를 따른다. 현재 안내: [진행 요약](../../Progress.md) · [종합 개발 계획](../development_plan/README.md) · [수동 검증](05_DECISIONS_AND_CHECKS.md).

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

## 2.5단계 — 검사 확장 구조 준비

범위: 기본 3개 검사 계획을 유지하면서 5개 검사와 실행 단계 구조를 표현한다. TMT-B·지연 회상은 capability 미지원으로 일반 실행을 차단한다. 실제 음성·TMT·회상 입력과 분석은 구현하지 않는다.

- [x] `ScreeningPlan`·`ScreeningStep`·phase·stepId·protocolId·선행 조건과 capability 검증을 추가했다.
- [x] 기본 계획은 3개 단계이며 controller 진행률·완료 조건은 계획 목록을 기준으로 계산한다.
- [x] 5개 검사 구조에서 지연 회상 학습→중간 단계→회상 순서와 중복 step/선행 조건을 검증한다.
- [x] TMT-B·지연 회상 capability가 없는 계획은 일반 실행을 시작하지 못한다. Mock 성공이나 자동 완료로 숨기지 않는다.
- [x] 주입 가능한 monotonic clock과 지연 회상 timing(학습 완료·회상 시작·actual delay·선택적 허용 범위)을 추가했다.
- [x] 1·2단계 흐름과 CDT PNG 회귀를 유지하고 가변 계획·미지원 계획·지연 시간 테스트를 추가했다.
- [ ] 사용자 emulator 수동 확인: 기본 3개 흐름·CDT 미리보기·재시도는 피드백 대기. 확장 계획 선택 UI는 제공하지 않으며 차단은 자동 테스트로 검증했다.

### 2.5단계 진행 기록 — 2026-10-09

- 변경: `domain/screening_plan.dart`, `domain/models.dart`, 기존 controller·Mock·app/copy, completed/partial fixture, screening/widget/extensibility 테스트와 fake clock. 루트 문서·프롬프트를 갱신했으며 이 작업은 devkit 원본을 수정하지 않았다.
- 자동 검증: `dart format lib test` 성공 (19개 Dart 파일), `flutter analyze` No issues found, `flutter test` 31개 전부 통과. 기존 CDT 수집·export·미리보기, 중단·늦은 응답 테스트 포함.
- 추가 검증: 2개 검사로 재배열한 실행·진행률·Mock 응답, 5개 검사/6단계의 고유 입력 묶음, 학습 없는 회상 차단, fake clock과 선택적 허용 범위, 미지원 시작·재시도·Mock 제출 차단, 확장 결과 목록과 누락 미평가를 확인했다.
- 환경: Flutter 3.47.5 / Dart 3.13.4. 의존성·Android/build 설정 변경 없음. 이번 APK 빌드는 미실행(빌드 관련 변경 없음), 기존 2단계 APK를 최신 산출물로 간주하지 않는다.
- 사용자 emulator 수동 확인: 미확인. 실제 그리기·PNG 일치·세션 흐름 확인은 아래 체크리스트와 `docs/05_DECISIONS_AND_CHECKS.md`를 사용한다.
- 제약: 구조 실행기는 실제 TMT/학습/회상 입력 화면이 아니다. 시간 protocol은 기본 미설정이며 임상 순서·채점은 없다. 세션 복원·음성·서버·모델은 미구현이다. 다음은 3단계 녹음이며 7단계에서 확장 입력/분석 capability를 구현한다.

## 3단계 — 음성 실제 입력

범위: 승인된 데모 자극, 마이크 권한, 그림 설명 녹음, SFT 타이머·녹음·중단 처리. 플러그인은 이때 추가한다.

- [x] permission granted/denied/permanently denied/unsupported와 설정 복귀를 구현·fake 검증했다. 실제 Android 권한 동작은 사용자 확인 대기다.
- [x] 요청/recorder 보고/실제 WAV header 확인값을 구분해 metadata에 기록하고 로컬 형식 불일치를 invalid로 처리한다.
- [ ] 실제 서버 수용 codec·sample rate·channels·duration 협의 및 검증 — 서버 미구현, 4단계 이후.
- [x] SFT monotonic 남은 시간, 늦은 tick과 시간 종료/수동 정지 경합에서 정지 한 번을 검증했다.
- [x] 배경 전환·중단·재녹음·빈/누락 파일·오류·dispose·늦은 응답을 검증했다.
- [x] 제출 전 재생/정지, 자체 그림 자극, PD 개발용 최대 시간, 제출 전후 파일 소유권과 세션 cleanup을 구현했다.
- [ ] emulator 마이크 입력과 실제 Android 기기 녹음을 확인한다. 미검증 항목은 기록한다.

### 3단계 진행 기록 — 2026-10-09

- 코드: domain/audio_input.dart·audio_ports.dart, data/platform_audio.dart·wav_validator.dart, presentation/audio_capture_controller.dart·audio_input_view.dart. 기존 models/plan/controller/Mock/app/copy, Android 권한/compileSdk, pubspec/lock와 테스트를 갱신했다.
- 기본 3개 흐름과 CDT PNG, Mock partial/error·가이드라인·프로그램 목록을 유지한다. TMT-B/회상은 계속 차단한다. 음성의 데모 완료 우회는 제거했다.
- protocol: PD 수동 정지/최대 120초, 자체 공원 장면 own_park_scene_v1. SFT 동물 범주/30초. 개발용 데모이며 임상 시간/규준이 아니다. PCM16 WAV 16000 Hz mono 요청 후 파일에서 별도 확인한다.
- 검증: format 성공, analyze No issues found, flutter test 54개 통과(기존 31개 회귀 + 녹음 23개), debug APK 성공. 최종 실행 결과는 Progress.md에 기록한다.
- 빌드: permission_handler_android가 compileSdk 37을 요구해 첫 SDK 36 빌드가 실패했다. 이미 설치된 SDK 37로 compileSdk만 맞춰 해결했다. minSdk 24/targetSdk 36과 AGP는 유지한다. 첫 native 빌드에서 Gradle이 CMake 3.22.1을 자동 설치했다. 프로젝트/Flutter/Android 폴더를 재생성하지 않았다.
- 수동 확인: 미확인. emulator-5554(API 35), SM A256N(API 36)이 연결된 것을 조회했지만 실제 마이크·재생·OEM lifecycle은 검증하지 않았다.
- 제약: Android 입력만 지원, app-private cache 임시 파일, 강제 종료 직후 즉시 삭제 보장 없음. 무음/발화 품질·서버 수용·ASR/모델/한국어 검증은 별도다. 다음은 4단계 API 연결이다.

## 4단계 — FastAPI Mock 서버 연결

범위: 필요하면 별도 backend/에 최소 FastAPI 서버 추가. 모델·LLM은 fixture. Flutter는 실제 HTTP·multipart·polling을 사용한다.

- [x] 서버 OpenAPI snapshot과 앱 serializer/fixture/파서·API 문서를 맞췄다.
- [x] 기존 API 35 AVD에서 호스트 health HTTP 200을 자동 확인했다. 사용자 앱 수동 확인은 별개다.
- [x] 합성 CDT PNG/stroke·WAV bytes/metadata를 실제 HTTP로 보내 서버 형식·소유권을 검증했다.
- [x] 같은 키 재전송·응답 유실·job 재조회·취소/늦은 응답·파일 lease 정리를 구현·검증했다.
- [x] 연결/서버 오류·실패/partial·guideline 실패를 구분하고 로컬 Mock 성공으로 대체하지 않는다.
- [x] 주입형 typed 프로그램 목록/상세를 API로 조회하고 추천·버전 정보를 보존한다.
- [ ] 사용자 emulator/실기기에서 동의·실제 그림/녹음·전송·재시도/중단·목록을 수동 확인한다.

### 4단계 진행 기록 — 2026-10-16

backend/app·requirements·OpenAPI·서버 테스트, AppConfig/ApiClient/ApiScreeningModule과 선택적 세션 release 경계, typed 프로그램/결과·주입형 UI, debug 전용 HTTP 설정을 추가했다. 결과는 결정적인 Mock이며 실제 모델/LLM/DB/퀴즈 실행은 추가하지 않았다. format/analyze·앱/서버·실제 loopback HTTP·debug APK 결과는 Progress 최신 기록을 따른다. 자동 AVD health 성공은 실제 마이크/사용자 조작 완료를 의미하지 않는다.

## 5단계 — 실제 모델·가이드라인 어댑터

이번 사용자 요청으로 **Mock 결과 기반 OpenAI 가이드라인 경계만** 연결했다. 서버 설정·Responses strict schema·출력/미평가/출처 검증·비동기 생성·중복/취소·가이드라인만 재시도와 Flutter 결과 후 갱신을 구현했다. 분석은 계속 Mock이며 실제 CDT/음성 모델 연결 완료가 아니다.

- [x] Mock 결과를 사용한 서버 OpenAI 어댑터와 실패/재시도 경계 구현 및 합성 API 테스트.
- [x] 결과를 유지한 가이드라인 pending/succeeded/failed와 출처 표시.
- [ ] OpenAI 키·모델을 설정한 실제 유료 호출: 현재 환경에 키/모델 없음, 미실행.
- [ ] emulator/실기기 수동 확인: 미확인.

범위: 팀이 제공한 실제 모델과 전처리 코드 연결. 모델 학습 자체는 별도 연구 트랙이다.

연결 책임은 [모듈 연결 설계](06_MODULE_INTEGRATION.md)를 따른다. 현재 mock 전용 결과 파서의 실제 모드/출처/버전 보존, 승인 영역·추천 규칙과 서버 LLM의 분리, 가이드라인 독립 조회/실패 처리까지 계약 테스트와 함께 보완한다.

- [ ] CDT의 score 체계·input preprocessing·model version을 확정한다.
- [ ] 한국어 음성의 ASR·전처리·특징·라벨·검증 조건을 확인한다.
- [ ] 추론·매핑·LLM 단계를 분리하고 output schema를 검증한다.
- [ ] 입력 부족·모델 실패·LLM 실패를 각각 처리한다.
- [ ] raw/ordinal score와 clinical domain 해석을 무근거로 등치하지 않는다.
- [ ] 실제와 Mock 데이터 출처가 화면·응답에서 구분된다.

연구 자료: PDF의 ViT+ordinal CDT, PROCESS-2 RF 기반 음성, ADNI TMT·회상 모델을 참고한다. 공개 자료의 모델 성능을 앱 성능으로 선언하거나 학습된 가중치가 있다고 가정하지 않는다.

## 6단계 — 인지 프로그램 1종 실행부터 확장

최신 사용자 요청에 따라 범위를 연속 활동 회차로 확장했다. 결과/가이드라인 한 화면→프로그램 안내→시작!→7유형 13개 데모 활동→완료로 연결했다. 기존의 영역별 목록/상세는 사용자 경로에서 제거했다. 콘텐츠/계획/수행 controller/renderer를 분리하고 추천 순서·monotonic 응답 시간·중복/중단/재시작을 지원한다. 실제 모델 기반 개인화·원문 대량 문항·활동 기록의 서버 저장은 후속이다. 아래 1종 우선 계획은 이전 설계다.

- [x] 연속 활동과 완료 화면, 결과·가이드라인 통합 구현.
- [x] 콘텐츠와 검사 결과를 분리하고 선별검사 점수에 활동 성적을 합산하지 않음.
- [x] 프로그램 로딩 실패/재시도, 중복 응답·중단·새 회차, fake clock 시간 테스트 추가.
- [x] format/analyze 통과, Flutter 71개 통과·live HTTP 6개 건너뜀. 큰 글씨에서 연속 13개 활동과 기존 검사 흐름 회귀 확인.
- [ ] 사용자 emulator/실기기 수동 확인: 미확인.

처음에는 자체 한국어 데모 활동 1종을 완성한다. 문항·렌더러·응답·완료 결과를 분리하고 이후 7영역 콘텐츠를 단계적으로 늘린다.

현재 Map 목록과 화면의 직접 Mock 생성은 typed 프로그램/문항 계약과 repository 주입으로 보완한다. 실제 데이터셋은 파일·정답 schema·라이선스·한국어 검수와 renderer 호환성을 확인한 유형부터 도입한다. 추천 ID 전달과 screening 성적/활동 성적 분리는 [연결 설계](06_MODULE_INTEGRATION.md)를 따른다.

제공 폴더 확인 후 첫 대상은 cognitive_health_data/references/demo/quiz.js의 한국어 2×2 모양 회전 2문항(matrix_rotation)으로 구체화했다. 기존 '도형 위치 찾기' 가정은 이 실제 콘텐츠/실행기 설계로 갱신한다. 이후 한국어 demo의 나머지 6개 유형과 검수한 원문 데이터는 요청 범위별로 추가하며 13 trial/19 원본 과제가 모두 구현된 것으로 간주하지 않는다.

- [ ] 목록→안내→실행→완료 흐름이 동작한다.
- [ ] 프로그램 수행 결과와 screening result를 구분한다.
- [ ] 데이터의 locale·version·사용 조건을 기록한다.
- [ ] 활동별 반응시간 측정과 앱 lifecycle을 확인한다.
- [ ] 제공 source trial→내부 payload/option/정답·출처/버전 변환과 콘텐츠 alias를 검증한다.
- [ ] 품질 flag·가변 보기 수·미지원 source/renderer·콘텐츠 버전 불일치를 처리한다.

## 7단계 — TMT-B·지연 회상

범위: 팀이 확정한 디지털 검사 protocol을 받아 확장한다. 확정 전에는 표시된 demo protocol만 구현한다.

### Q5 앱 연동 계획 — 2026-11-20

1. 기존 6단계 실행기에 한국어 단어 학습·즉시 회상, 숫자와 가나다 글자 선 잇기, 지연 회상을 연결한다. 단어 목록과 배열은 앱 개발용 데모다.
2. TMT-B 시간·순서 오류·제한 시간에 남은 항목 수와 즉시·지연 회상 정답 수를 기존 `metadata.q5_input`에 담는다. 회상에 입력한 단어는 앱에서 채점하고, 서버에는 수치만 제출한다.
3. `q5_result`를 별도 결과로 표시한다. Q5가 비활성화됐거나 입력이 불완전하면 미평가로 표시한다. 결과에 앱과 ADNI 측정 절차의 차이를 안내한다.
4. 합성 입력으로 정상·시간 초과·건너뛰기와 HTTP 경로를 검증하고, 실기기 조작성과 팀 프로토콜 검증 결과를 별도로 기록한다.

- [x] 2.5단계의 분리된 phase 구조에서 학습·즉시 회상과 지연 회상 입력이 동작한다.
- [ ] 중간 과제·실제 지연 간격·범위 이탈 flag를 관리한다.
- [ ] TMT 선택 순서·오류·완료·중단·장치 정보를 기록한다.
- [ ] ADNI 입력과 앱 입력의 차이를 문서화했다.
- [ ] 3개/5개 task plan을 설정으로 선택하고 controller를 복제하지 않는다.

구현 및 검증: 5종 데모 계획이 기본 앱에서 동작한다. TMT-B의 5분 제한과 완료·시간 초과 수치를 테스트했다. 회상 점수와 실제 지연 간격을 기록하며, 지연 범위는 팀 프로토콜에서 확정한다. `flutter analyze` 통과, Flutter 206개 통과(서버 연결 조건으로 9개 건너뜀), 실제 Q5 모델을 활성화한 로컬 HTTP 테스트 8개 통과, 백엔드 143개 통과. Android 연결 기기가 없어 실기기 조작성은 미확인이다.

로컬 Chromium에서는 CDT·음성을 건너뛰고 합성 단어를 입력해 선 잇기·회상 수치 제출, 실제 Q5 결과 표시, 인지 건강 프로그램 시작을 확인했다. 두 Q5 업로드에는 검사 수치와 세션 정보가 담겼고 회상 단어와 파일 파트는 없었다.

## 진행 기록 형식

단계 / 날짜 / 구현 파일 / 자동 검증 / 수동 검증 / 남은 제약. Codex가 테스트를 실행하지 못했다면 '미실행: 이유'로 기록한다. 사용자 emulator 확인은 실제 피드백이 있을 때만 완료 체크한다.

문서만 정리하면 링크·상태·diff 확인 결과를 별도 기록하고 과거 앱 테스트 날짜를 갱신하지 않는다. 2026-10-14 작업은 README/Progress/설계·계약·검증 안내와 전용 프롬프트 정리이며 4~7단계 구현이나 앱 수동 확인 완료가 아니다.

2026-10-15에는 스크리닝·퀴즈 프로그램·LLM 연결 확장성을 코드로 점검하고 06_MODULE_INTEGRATION.md와 관련 문서/프롬프트를 갱신했다. 연결 코드는 미구현이며 앱 검증·수동 확인을 새로 완료 처리하지 않았다.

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
