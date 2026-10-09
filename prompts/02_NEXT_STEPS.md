# 단계별 후속 Codex 프롬프트

이전 단계의 완료 조건을 확인한 뒤 필요한 코드 블록 하나만 입력합니다. 전체를 한 번에 입력하지 않습니다. 각 단계는 현재 repository와 AGENTS.md를 다시 기준으로 삼습니다.

## 2단계: 시계 그리기

```text
말랑뇌 만들기의 1단계 Mock 흐름을 유지하면서 docs/04_ROADMAP.md의 2단계를 구현해줘. AGENTS.md와 요구사항·아키텍처·API 계약을 읽고 기존 CDT placeholder를 실제 그리기 화면으로 바꿔줘.

pointer down/move/up/cancel을 stroke 단위로 기록하고, 0~1 좌표·검사 시작 기준 monotonic elapsedMs·canvas/export 크기·전체 수행 시간을 보존해줘. 완성 PNG와 stroke JSON이 같은 attempt에 속하게 만들어줘. 빈 입력을 차단하고, 다시 그리기는 새 attempt로 처리해줘. 이탈·취소·export 실패를 처리해줘.

시계 지시 시간과 채점 protocol은 임의의 임상 기준으로 확정하지 말고 표시된 demo protocol 설정을 사용해줘. 분석은 기존 Mock을 유지하며 실제 그림 입력과 데모 분석을 UI에서 구분해줘. 이번 단계에는 음성이나 서버를 추가하지 마.

의미 있는 수집·상태 테스트, format/analyze/test를 수행하고 PNG 확인 방법과 emulator 수동 확인 순서를 보고해줘. 실행하지 못한 확인은 미확인으로 기록해줘.
```

## 2.5단계: 검사 확장 구조 준비 (3단계 전에 수행)

[2.5단계 전용 재현 프롬프트](02_5_EXTENSIBILITY.md)를 사용합니다. 진행 순서는 1 → 2 → 2.5 → 3 → 4 → 5 → 6 → 7입니다. 구조 준비 완료가 TMT-B·지연 회상 실제 수행 완료를 뜻하지 않습니다.

## 3단계: 그림 설명·의미 유창성 녹음

현재 2.5단계 구조를 유지하는 상세 구현 요청은 [3단계 전용 프롬프트](03_AUDIO_INPUT.md)를 사용합니다. 아래 블록은 간단한 버전입니다.

```text
docs/04_ROADMAP.md의 3단계를 구현해줘. 기존 CDT와 Mock 결과 흐름을 유지하고 picture_description과 semantic_fluency의 입력을 실제 음성 녹음으로 바꿔줘.

현재 SDK와 recorder 패키지 공식 문서·서버 수용 형식을 확인해 필요한 최소 의존성만 추가해줘. 권한 요청/거부/영구 거부, 준비·녹음·정지·파일 검증·재녹음, 빈 파일, recorder 오류, 앱 background와 dispose를 처리해줘. codec·sample rate·channels·duration·protocol·stimulus/category를 metadata에 기록해줘.

그림 설명은 사용 조건이 확인되지 않은 원본 검사 그림을 복사하지 말고 명시적인 자체 데모 자극을 사용해줘. SFT 범주·제한 시간은 demo protocol 설정으로 두고 monotonic clock으로 남은 시간을 계산하며 종료 시 한 번만 정지해줘. 앱 background나 중단 시 유효 완료로 처리하지 마.

전사·단어 채점·임상 판정은 구현하지 말고 기존 Mock 분석으로 넘겨줘. 실제 녹음과 Mock 분석 표시를 구분해줘. recorder interface fake를 사용해 lifecycle·권한·시간 종료를 테스트하고 가능한 format/analyze/test를 실행해줘. emulator/실기기에서 녹음 파일 확인 순서와 미검증 항목을 알려줘.
```

## 4단계: FastAPI Mock HTTP 연결

```text
docs/04_ROADMAP.md의 4단계를 구현해줘. 먼저 연결할 기존 FastAPI 소스/OpenAPI가 repository에 있는지 확인해줘. 있으면 docs/03_API_CONTRACT.md와 비교해 계약을 맞추고, 없으면 backend/에 최소 FastAPI Mock 서버를 만들어줘. API 계약은 제안이므로 이미 구현됐다고 가정하지 마.

health, session/attempt 생성, image+stroke/audio multipart 업로드, analysis 생성·상태 조회, program 조회를 연결해줘. 서버 결과는 결정적인 fixture를 사용하며 실제 모델·LLM은 이번 범위 밖이야. ANALYSIS_MODE와 API_BASE_URL 설정을 추가하고 Android emulator의 호스트 접근, INTERNET 권한과 개발용 HTTP 설정을 확인해줘. release에 개발용 HTTP 예외를 넓게 적용하지 마.

업로드 동의, input/asset 일치 검증, Idempotency-Key, timeout 후 같은 job 다시 조회, 취소 후 늦은 응답, partial/failure, LLM 결과 실패를 처리해줘. 네트워크 실패를 Mock 성공으로 대체하지 마. 로컬 개발 fixture로만 테스트하고 raw audio·전사문·그림·비밀키를 로그에 출력하지 마.

양쪽 serializer/fixture/OpenAPI 계약을 검증하고 앱·서버 실행 명령, 설정, emulator 확인 순서, 실제 수행한 테스트와 남은 배포 제한을 보고해줘.
```

## 5단계: 실제 모델·LLM 연결

```text
docs/04_ROADMAP.md의 5단계로 진행해줘. 먼저 팀이 제공한 모델 가중치·전처리·추론 코드·출력 라벨·버전·검증 정보를 확인해줘. 없는 것은 만들어낸 가중치나 임의 점수로 대체하지 말고 필요한 파일을 정확히 알려줘. 제공된 부분은 계속 연결해줘.

CDT ViT ordinal adapter, speech ASR/feature/classifier adapter, 결과 정규화, 인지 영역 매핑, 가이드라인 생성을 각각 분리해줘. Flutter 계약은 유지하고 scoring_system/model_version/mapping_version/protocol을 응답에 넣어줘. 한국어 음성·디지털 입력과 연구 데이터 차이를 기록해줘.

검증되지 않은 임상 threshold·confidence·diagnosis를 만들지 마. 신뢰도 정보가 없으면 값이 없다고 표시하고, 평가되지 않는 domain을 정상으로 표시하지 마. LLM은 승인된 구조화 결과를 전체→영역→검사 순서로 설명하게 하고 점수·진단을 생성하지 않게 해줘. 서버에만 비밀키를 두고 결과 schema·금지 표현·fallback을 검증해줘. 실제 모델 실패와 LLM 실패를 구분해줘.

실제와 Mock 출처를 명확히 표시하고 계약 테스트·실패 시나리오·가능한 analyze/test를 실행한 뒤 남은 모델/한국어 검증 제약을 보고해줘.
```

## 6단계: 프로그램 1종 실행

```text
docs/04_ROADMAP.md의 6단계 첫 범위만 구현해줘. 프로그램 목록에서 자체 한국어 데모 '도형 위치 찾기' 1종을 선택하고 안내→실행→완료 화면을 만들자. stimulus 구조, renderer, 응답/반응시간, 완료 summary를 분리해줘. 입력은 자료의 인지 영역 매핑과 연결하되 데모 추천임을 표시해줘.

원본 영어 문항 전체를 넣지 말고 자체 소량 콘텐츠로 시작해줘. 반복 실행·중단·미지원 stimulus를 처리하고 프로그램 성적을 screening score에 합산하지 마. 기존 검사 흐름을 유지하고 실행·완료에 필요한 테스트와 emulator 확인 순서를 제공해줘.
```

## 7단계: TMT-B·지연 회상 확장

```text
docs/04_ROADMAP.md의 7단계를 구현할 준비 상태를 확인해줘. 팀이 확정한 TMT-B/지연 회상 protocol이 있으면 사용하고, 없으면 명확한 demo protocol로만 구현해줘. 임상 기준을 추정하지 마.

3개/5개 task plan을 설정으로 선택하고 controller를 복제하지 마. 지연 회상은 단어 학습→중간 과제→회상 순서로 구성하고 학습 종료부터 회상 시작까지 실제 시간과 범위 이탈 quality flag를 기록해줘. TMT-B는 배열·선택 순서·오류·완료 시간·중단·장치 metadata를 기록해줘.

디지털 입력과 ADNI 연구 입력을 같은 것으로 취급하지 말고 기존 결과 계약·미평가 domain·프로그램 mapping을 갱신해줘. 상태 순서·학습 없는 회상 차단·실제 지연 간격·TMT 오류·중단 테스트와 emulator 확인 순서를 보고해줘.
```

## 오류가 났을 때

아래 프롬프트 마지막에 실제 오류 로그를 붙입니다. API 키·전사문·개인 데이터는 제거하세요.

```text
현재 말랑뇌 Flutter 프로젝트에서 아래 오류를 해결해줘. AGENTS.md와 현재 단계의 문서를 읽고 최근 변경·실제 SDK/의존성·오류 발생 경로를 확인해줘. 앱을 재생성하거나 관련 없는 구조를 전면 교체하지 마. 원인을 찾고 필요한 최소 코드를 수정한 뒤 실패했던 명령과 관련 검증을 다시 실행해줘. 실행 불가능한 확인은 명확히 표시하고 원인·변경 파일·재현/확인 방법을 알려줘.

현재 단계:
실행한 명령 또는 화면 동작:
오류 로그:
```
