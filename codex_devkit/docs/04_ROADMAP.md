# 04. 개발 단계와 완료 조건

현재 상태: Flutter 설치, 기본 counter 앱 테스트, emulator 연결 완료. 실제 app shell 소스 존재 여부는 Codex가 확인해야 한다. 아래 체크박스는 아직 구현·검증 완료를 뜻하지 않는다.

## 1단계 — Flutter Mock 전체 흐름

범위: 기존 앱 확인, 한국어 theme/home, 안내, 3개 placeholder 검사, controller/module, 분석 대기, 결과·프로그램 목록. 목표는 서버·플러그인 없이 emulator에서 연결되는 앱이다.

- [ ] 기존 코드와 SDK/의존성을 확인하고 재사용 범위를 보고했다.
- [ ] 홈→안내→CDT→그림 설명→SFT→결과→목록 흐름이 동작한다.
- [ ] 데모 결과 표시, 미평가 영역 표시, 새 세션 초기화가 동작한다.
- [ ] 중복 탭·중단·partial/error fixture를 처리한다.
- [ ] controller 순서·초기화·늦은 응답과 결과 파싱을 검증했다.
- [ ] format/analyze/test 결과와 emulator 수동 확인을 기록했다.

## 2단계 — CDT 실제 입력

범위: canvas, strokes, monotonic time, PNG export, attempt reset, 빈 입력 차단. 분석은 아직 Mock이다.

- [ ] 실제 그림·stroke JSON·수행 시간을 같은 attempt로 묶는다.
- [ ] 좌표·시각이 유효하고 PNG가 열리며 stroke와 결과 그림이 일치한다.
- [ ] 다시 그리기·이탈·pointer cancel을 처리한다.
- [ ] UI에 '그림 수집 완료 / 데모 분석'을 구분한다.

## 3단계 — 음성 실제 입력

범위: 승인된 데모 자극, 마이크 권한, 그림 설명 녹음, SFT 타이머·녹음·중단 처리. 플러그인은 이때 추가한다.

- [ ] permission denied/permanently denied가 정상 UI로 처리된다.
- [ ] 파일 codec·sample rate·channels·duration이 서버 계약과 맞는다.
- [ ] SFT 시간이 끝나면 녹음이 한 번만 정지한다.
- [ ] 배경 전환·중단·재녹음·빈 파일·dispose를 처리한다.
- [ ] emulator 마이크 입력과 실제 Android 기기 녹음을 확인한다. 미검증 항목은 기록한다.

## 4단계 — FastAPI Mock 서버 연결

범위: 필요하면 별도 backend/에 최소 FastAPI 서버 추가. 모델·LLM은 fixture. Flutter는 실제 HTTP·multipart·polling을 사용한다.

- [ ] 서버 OpenAPI와 docs/03_API_CONTRACT.md를 맞췄다.
- [ ] emulator가 호스트 health endpoint에 접근한다.
- [ ] CDT·음성 bytes와 metadata를 업로드하고 수신 형식을 검증한다.
- [ ] job 조회·timeout·재시도·중복 생성·취소 후 응답을 처리한다.
- [ ] 서버 정지·실패·partial에서 Mock 정상 결과로 바뀌지 않는다.
- [ ] 프로그램 목록을 API로 불러온다.

## 5단계 — 실제 모델·가이드라인 어댑터

범위: 팀이 제공한 실제 모델과 전처리 코드 연결. 모델 학습 자체는 별도 연구 트랙이다.

- [ ] CDT의 score 체계·input preprocessing·model version을 확정한다.
- [ ] 한국어 음성의 ASR·전처리·특징·라벨·검증 조건을 확인한다.
- [ ] 추론·매핑·LLM 단계를 분리하고 output schema를 검증한다.
- [ ] 입력 부족·모델 실패·LLM 실패를 각각 처리한다.
- [ ] raw/ordinal score와 clinical domain 해석을 무근거로 등치하지 않는다.
- [ ] 실제와 Mock 데이터 출처가 화면·응답에서 구분된다.

연구 자료: PDF의 ViT+ordinal CDT, PROCESS-2 RF 기반 음성, ADNI TMT·회상 모델을 참고한다. 공개 자료의 모델 성능을 앱 성능으로 선언하거나 학습된 가중치가 있다고 가정하지 않는다.

## 6단계 — 인지 프로그램 1종 실행부터 확장

처음에는 자체 한국어 데모 활동 1종을 완성한다. 문항·렌더러·응답·완료 결과를 분리하고 이후 7영역 콘텐츠를 단계적으로 늘린다.

- [ ] 목록→안내→실행→완료 흐름이 동작한다.
- [ ] 프로그램 수행 결과와 screening result를 구분한다.
- [ ] 데이터의 locale·version·사용 조건을 기록한다.
- [ ] 활동별 반응시간 측정과 앱 lifecycle을 확인한다.

## 7단계 — TMT-B·지연 회상

범위: 팀이 확정한 디지털 검사 protocol을 받아 확장한다. 확정 전에는 표시된 demo protocol만 구현한다.

- [ ] 학습 단계와 지연 회상 단계가 분리돼 있다.
- [ ] 중간 과제·실제 지연 간격·범위 이탈 flag를 관리한다.
- [ ] TMT 선택 순서·오류·완료·중단·장치 정보를 기록한다.
- [ ] ADNI 입력과 앱 입력의 차이를 문서화했다.
- [ ] 3개/5개 task plan을 설정으로 선택하고 controller를 복제하지 않는다.

## 진행 기록 형식

단계 / 날짜 / 구현 파일 / 자동 검증 / 수동 검증 / 남은 제약. Codex가 테스트를 실행하지 못했다면 '미실행: 이유'로 기록한다. 사용자 emulator 확인은 실제 피드백이 있을 때만 완료 체크한다.
