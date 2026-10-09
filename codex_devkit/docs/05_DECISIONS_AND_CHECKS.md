# 05. 확정 사항·질문·검증 체크리스트

## 1. 이미 확인한 상태

Flutter 설치, counter 앱 실행, emulator 연결은 사용자 확인 사항이다. 이 대화에서 실제 repository는 제공되지 않았다. PPTX/PDF는 기능 참고 자료이지 컴파일 가능한 코드나 모델·콘텐츠 파일이 아니다.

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
