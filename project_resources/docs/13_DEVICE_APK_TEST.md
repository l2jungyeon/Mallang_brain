# 13. 실기기 APK 테스트 — 무선 디버깅으로 실제 모델 서버에 연결

작성 2026-11-21 이채욱. Galaxy A25 + Windows PC로 실제 진행한 순서를 정리했다. 대상: 팀 4명. release·debug APK 모두 같은 방법을 쓴다.

## 0. 한눈에 보기

```
휴대폰 앱 ──127.0.0.1:<포트>──▶ [adb reverse, 와이파이] ──▶ PC localhost:<포트> ──▶ [VS Code 포트 전달 / SSH 터널] ──▶ AWS 서버 127.0.0.1:<포트> (분석 서버)
```

- 앱은 자기 휴대폰 주소 `127.0.0.1`로 요청한다. adb가 그 요청을 PC로 넘기고, PC가 다시 서버로 넘긴다.
- 서버에 HTTPS 주소가 생기면 이 과정 없이 휴대폰이 서버에 바로 붙는다. 계획: [12_HTTPS_SERVER](../development_plan/12_HTTPS_SERVER.md)
- 모든 단계를 한 번 하는 데 20–30분, 이후에는 4·6단계만 반복한다.

**포트는 사람마다 따로 쓴다.** 서버의 `개발 포트 + 10000`을 쓴다. APK에는 포트가 박혀 있어서, 내 포트로 빌드한 APK를 내 서버와 함께 쓴다.

| 이름 | 개발 포트 (`$MALLANG_PORT`) | 실기기 포트 |
|---|---|---|
| 이채욱 | 8010 | 18010 |
| 김지웅 | 8020 | 18020 |
| 이정연 | 8030 | 18030 |
| 이희상 | 8040 | 18040 |

아래 명령의 `18010`은 각자 포트로 바꾼다.

## 1. release와 debug의 차이

| | release | debug |
|---|---|---|
| 크기 | 약 59 MB | 약 175 MB |
| 서버 연결 | 휴대폰 루프백(`127.0.0.1`·`localhost`)만 http 허용, 나머지는 HTTPS만 (`main/res/xml/release_network_security.xml`) | 개발용 주소 몇 개(`127.0.0.1`, `localhost`, `10.0.2.2` 등)에 http 허용 (`debug/res/xml/development_network_security.xml`) |
| 빌드 옵션 | `ANALYSIS_MODE`를 꼭 지정해야 함. http면 `API_BASE_URL`도 필요. 빠뜨리면 앱이 시작 화면에서 설정 오류를 보여 줌(데모로 몰래 넘어가지 않음) | 빠뜨리면 앱 내부 Mock(데모)로 동작 |
| 개발용 버튼 | 숨김 | 보임(퀴즈 미리보기, 수집한 그림 확인, 유형별 화면 테스트) |
| 서명 | 지금은 debug 키(배포용 키 아님) | debug 키 |

두 빌드가 같은 debug 키로 서명돼 있어서, 휴대폰에 서로 덮어 설치(`install -r`)할 수 있다.

## 2. APK 빌드 (서버, VS Code 원격 터미널)

```bash
cd /home/ubuntu/work/<이름>/Mallang_brain
PORT=$((MALLANG_PORT + 10000))
mlock claim .build "실기기 APK 빌드"          # build/ 폴더를 같이 쓰므로 잠금
# release
flutter build apk --release --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://127.0.0.1:$PORT
mkdir -p build/device && cp build/app/outputs/flutter-apk/app-release.apk build/device/mallang-$MALLANG_USER-release.apk
# debug (필요할 때)
flutter build apk --debug --dart-define=ANALYSIS_MODE=http --dart-define=API_BASE_URL=http://127.0.0.1:$PORT
cp build/app/outputs/flutter-apk/app-debug.apk build/device/mallang-$MALLANG_USER-debug.apk
mlock release .build
```

- 빌드는 1–2분 걸린다. `build/`는 git에서 빠져 있어 APK가 저장소에 올라가지 않는다.
- 서버 없이 데모 화면만 볼 때는 `--dart-define=ANALYSIS_MODE=mock`으로 빌드한다(`API_BASE_URL` 불필요).

**PC로 받기:** VS Code 탐색기 → `build/device/` → APK 오른쪽 클릭 → **Download…** → "다운로드" 폴더에 저장한다. 터미널을 쓰면 `scp <서버 별칭>:/home/ubuntu/work/<이름>/Mallang_brain/build/device/<파일> .`

## 3. 분석 서버 실행 (서버)

창을 닫아도 계속 돌도록 tmux 안에서 실행한다.

```bash
tmux new -s device
cd /home/ubuntu/work/<이름>/Mallang_brain
PORT=$((MALLANG_PORT + 10000))
CDT_PRELOAD=1 REAL_ANALYZERS=cdt,speech,tmt_recall GUIDELINE_MODE=mock \
  backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port $PORT --no-access-log --log-level warning
# 약 25초 뒤 준비. 빠져나오기: Ctrl+B 누른 뒤 D. 다시 보기: tmux attach -t device
curl -s http://127.0.0.1:$PORT/api/v1/health    # "analysis_mode":"mixed" 이면 세 모델 켜짐
```

- LLM 결과 설명 테스트 방법·비용·오류 코드: [14_LLM_GUIDELINE](14_LLM_GUIDELINE.md).
- `GUIDELINE_MODE=mock`이면 고정 설명이 나온다. LLM 설명(Claude)을 보려면 `backend/.env`에 게이트웨이 키(`LLM_API_KEY`)가 들어간 뒤 `GUIDELINE_MODE=mock`을 빼고 `set -a; . backend/.env; set +a`를 먼저 실행한다. 키가 없으면 결과 화면에 `LLM_NOT_CONFIGURED`가 뜬다.
- 모델 하나만 확인하려면 `REAL_ANALYZERS=cdt`처럼 줄인다. Q5는 `tmt_recall`을 직접 적어야 켜진다(`all`로는 안 켜짐).

## 4. 서버 포트를 PC로 가져오기 (PC)

- VS Code 아래쪽 **포트** 탭 → **포트 전달** → 내 포트(예: `18010`)를 입력한다.
- "로컬 주소"가 같은 번호(`localhost:18010`)여야 한다. 다른 번호가 붙으면 PC에서 그 포트를 쓰는 프로그램을 끄고 다시 전달한다.
- VS Code 대신 터미널을 쓰면: `ssh -N -L 18010:127.0.0.1:18010 <서버 별칭>` (창을 열어 둔다)
- 확인: PowerShell에서 `curl.exe http://127.0.0.1:18010/api/v1/health` → `"status":"ok"`

## 5. adb 설치와 휴대폰 준비 (처음 한 번)

**PC:** `winget install Google.PlatformTools` 실행 후 새 PowerShell 창에서 `adb version`으로 확인한다. winget이 없으면 Android 개발자 사이트에서 platform-tools를 받아 압축을 풀고 그 폴더에서 실행한다.

**휴대폰 (Galaxy, One UI 기준):**
1. 설정 → 휴대전화 정보 → 소프트웨어 정보 → **빌드번호** 7번 누르기 → "개발자 모드를 켰습니다"
2. 설정 → 보안 및 개인정보 보호 → **자동 차단**이 켜져 있으면 끈다(켜져 있으면 adb 설치가 막힘)
3. PC와 **같은 와이파이**에 연결한다
4. 설정 → 개발자 옵션 → **무선 디버깅** 켜기 → "이 네트워크에서 무선 디버깅을 허용할까요?" 허용

## 6. 연결 → 통로 → 설치 (PC PowerShell)

```powershell
# (1) 페어링: 휴대폰 무선 디버깅 → "페어링 코드로 기기 페어링" 화면의 IP:포트와 6자리 코드
adb pair 192.168.x.x:<페어링 포트>
# (2) 연결: 무선 디버깅 첫 화면의 "IP 주소 및 포트" (페어링 포트와 다름)
adb connect 192.168.x.x:<디버깅 포트>
adb devices                                  # "192.168.x.x:포트  device" 가 보이면 성공
# (3) 통로: 휴대폰 127.0.0.1:18010 → PC 18010
adb reverse tcp:18010 tcp:18010
adb reverse --list                           # tcp:18010 tcp:18010 한 줄 확인
# (4) 설치: 다운로드 폴더의 APK
adb install -r "$env:USERPROFILE\Downloads\mallang-<이름>-release.apk"
```

- 처음 실행하면 `* daemon not running; starting now`가 나온다. 정상이다.
- 페어링은 휴대폰마다 한 번만 하면 된다. 다음부터는 (2)부터 한다. 디버깅 포트는 무선 디버깅을 껐다 켤 때마다 바뀐다.
- 설치 중 `Performing Streamed Install`이 나오면 PC의 APK를 휴대폰으로 보내 설치하는 중이다. 1–2분 뒤 `Success`가 나온다. 그사이 휴대폰에 "Play 프로텍트" 창이 뜨면 휴대폰에서 **설치**(또는 **자세히 → 그래도 설치**)를 누른다.

## 7. 앱에서 확인할 것

1. 휴대폰 크롬으로 `http://127.0.0.1:18010/api/v1/health`를 연다. JSON이 보이면 휴대폰 → PC → 서버 전체 통로가 연결된 것이다.
2. 앱 실행 → **검사 시작** → "그림·음성·검사 수치의 개발 서버 전송에 동의" 체크 → **데모 검사 시작**
3. 6단계 진행:
   - 단어 학습·즉시 회상(글자 입력)
   - 시계 그리기(손가락)
   - 그림 설명 녹음(15초 이상 말하기)
   - 의미 유창성(60초 동안 동물 이름 말하기)
   - 선 잇기(25칸, 5분 제한)
   - 지연 회상
   - 마이크 권한 창이 뜨면 허용한다.
4. 결과 화면:
   - 맨 위: "실제 모델 분석 포함 · 진단 아님"
   - 검사별 상태: "모델 분석 완료" 또는 "평가 불가 · 데이터 부족"(사유 확인)
   - Q5 결과: "추가 확인을 권합니다 / 신호가 감지되지 않았습니다"
   - 영역별 결과: 추가 확인 권장 / 연습 권장 / 신호 없음 / 모델 참고 결과. 판정 근거 문장도 함께 나온다([11_DOMAIN_RULES](../development_plan/11_DOMAIN_RULES.md)).
   - 가이드라인: `GUIDELINE_MODE=mock`이면 "고정 데모 가이드라인 · LLM 생성 아님". 게이트웨이 키를 넣고 LLM 모드로 띄우면 "Claude(AWS Bedrock) 생성 가이드라인"
5. **인지 건강 프로그램 시작!**: 권장 영역 활동이 먼저 나오는지, 1회차를 끝까지 할 수 있는지 본다.
6. 기록할 것:
   - 기기·OS·APK 종류(release/debug)·빌드 시각, 서버 `REAL_ANALYZERS`
   - 검사별 결과 상태, 막힌 단계와 오류 문구
   - 원본 그림·음성·화면 속 개인정보는 기록·공유하지 않는다
   - 결과는 [05_DECISIONS_AND_CHECKS](05_DECISIONS_AND_CHECKS.md)에 남긴다

## 8. 자주 나는 문제

| 증상 | 원인 | 해결 |
|---|---|---|
| `adb.exe: forward takes two arguments` | `tcp: 18010`처럼 콜론 뒤에 띄어쓰기 | `adb reverse tcp:18010 tcp:18010` |
| `adb.exe: more than one device/emulator` | 같은 휴대폰이 IP:포트와 자동 검색 이름(`adb-R5C…`)으로 두 번 잡힘, 또는 에뮬레이터가 켜져 있음 | `adb -s 192.168.x.x:<포트> reverse tcp:18010 tcp:18010`처럼 기기를 지정하거나, `adb devices`에서 다른 줄을 `adb disconnect <이름>`으로 끊기 |
| `adb reverse -list` → `forward takes two arguments` | 대시를 하나만 씀 | `adb reverse --list` |
| `failed to stat ...apk: No such file or directory` | 현재 폴더(예: `C:\WINDOWS\System32`)에 APK가 없음 | 전체 경로를 쓰거나, APK 파일을 PowerShell 창에 끌어다 놓기 |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | 다른 키로 서명된 같은 앱이 이미 있음 | `adb uninstall com.example.mallang_brain` 후 다시 설치 |
| `adb devices`에 안 보이거나 `offline` | 와이파이가 바뀜, 휴대폰이 잠듦, 무선 디버깅 꺼짐 | 무선 디버깅을 다시 켜고 `adb connect` → `adb reverse`를 다시 실행(reverse는 연결이 끊기면 사라짐) |
| 앱: "서버에 연결하지 못했습니다" | 통로 중 한 곳이 끊김 | 휴대폰 크롬 health → PC `curl.exe` health → 서버 `curl` health 순서로 끊긴 곳을 찾는다 |
| 앱 시작 화면: "배포 빌드에는 ANALYSIS_MODE…" | release 빌드 옵션을 빠뜨림 | 2단계 명령대로 다시 빌드 |
| 결과 화면 `LLM_NOT_CONFIGURED` | LLM 모드인데 게이트웨이 키가 없음 | 키를 `backend/.env`에 넣거나 `GUIDELINE_MODE=mock`으로 다시 실행 |
| 결과 화면 `LLM_QUOTA_EXHAUSTED` | 게이트웨이 1인·교육 한도 소진 | 담당 교수님·운영자에게 한도 추가 요청 |
| 첫 결과까지 오래 걸림 | 서버 시작 직후 첫 분석(CDT CPU 추론) | 앱이 최대 90초까지 기다린다. 서버 시작 후 한 번 미리 돌려 두면 빨라진다 |
| 그림 설명·유창성이 "평가 불가" | 그림 설명 15초 미만, 유창성 45–75초 밖, 너무 조용하거나 시끄러움 | 조용한 곳에서 정해진 시간만큼 말한다 |
| 앱을 잠깐 나갔다 오니 검사가 끝남 | 설계상 앱 전환·화면 꺼짐 시 세션을 중단(복원 없음) | 검사 중에는 앱을 떠나지 않는다 |

## 9. 끝낼 때

```bash
# 서버
tmux attach -t device   # Ctrl+C로 서버 종료 후 exit
```
```powershell
# PC
adb reverse --remove-all
adb disconnect
```
휴대폰에서는 무선 디버깅을 끈다. 다른 사람이 쓰는 포트·서버·tmux 세션은 끄지 않는다.
