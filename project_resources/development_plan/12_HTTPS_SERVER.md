# 12. 서버 HTTPS 연결 — USB 없이 휴대폰에서 실제 모델 사용

기준일 2026-11-21. 작성 이채욱. 대상: 팀 4명. 목표는 release APK가 USB·무선 adb 없이 인터넷(와이파이·모바일 데이터)으로 AWS 서버의 실제 모델(CDT·음성·Q5)을 쓰는 것이다.

## 1. 왜 필요한가

- 앱은 건강 정보(그림·음성·검사 수치)를 보내므로 release 빌드에서 **암호화 안 된 http를 막아 두었다**(`android/app/src/main/res/xml/release_network_security.xml`, 휴대폰 자신의 127.0.0.1만 예외).
- 지금 서버에는 HTTPS 주소가 없어서, 휴대폰 → (adb reverse) → PC → (SSH 터널) → 서버로 돌아가야 한다.
- 서버에 HTTPS 주소가 생기면 APK를 그 주소로 빌드하기만 하면 된다. 앱 코드 변경은 없다.

## 2. 추천 방법: DuckDNS 무료 도메인 + Caddy 자동 HTTPS

```
휴대폰 ──https://<이름>.duckdns.org/api/v1/...──▶ AWS 서버 443 [Caddy: 인증서 자동 발급·갱신]
                                                         └─▶ 127.0.0.1:8100 [시연용 FastAPI, 세 모델]
```

| 방법 | 장점 | 단점 | 판단 |
|---|---|---|---|
| **DuckDNS + Caddy + Let's Encrypt** | 무료. 주소가 고정이라 APK를 다시 빌드할 일이 없음. Caddy가 인증서 발급·갱신을 자동으로 함. 암호화가 **우리 서버에서** 풀려 제3자가 검사 데이터를 보지 않음 | 보안그룹에서 80·443 포트를 열어야 함 | **추천** |
| Let's Encrypt IP 주소 인증서 (2026-01 정식) | 도메인이 필요 없음 | 인증서 수명 6일. 서버를 껐다 켜서 IP가 바뀌면 APK를 다시 빌드해야 함 | 차선 |
| Cloudflare Tunnel | 포트를 열지 않아도 됨 | 암호화가 Cloudflare에서 풀림(건강 데이터가 외부 업체를 거침). 임시 터널은 주소가 매번 바뀜. 고정 주소는 자기 도메인이 필요함 | 보안그룹을 못 열 때만 |
| AWS ALB + ACM 인증서 | AWS 표준 방식 | 직접 소유한 도메인과 로드밸런서 비용이 필요. 수업 계정 권한 제약 가능 | 과함 |
| http 그대로 허용 | 작업 없음 | 건강 데이터가 평문으로 오감 | 금지 |

확인한 사실(11-21):
- 서버는 Ubuntu 24.04이고 sudo를 쓸 수 있다. 공인 IP는 15.164.95.14이다. 80·443 포트는 비어 있다.
- `duckdns.org`는 Public Suffix List에 있다. 그래서 Let's Encrypt 발급 한도가 서브도메인마다 따로 적용된다.
- Caddy는 DNS가 서버를 가리키고 80·443이 열려 있으면 인증서를 자동으로 받고 계속 갱신한다.
- 서버 업로드 한도는 13 MB이다(`BodyLimit`).

## 3. 단계와 담당

**진행 상황 (2026-11-26 이채욱) — 연결 완료: `https://mallang-brain.duckdns.org`**

| # | 상태 | 내용 |
|---|---|---|
| 1 DuckDNS | ✅ | `mallang-brain.duckdns.org` → 15.164.95.14 |
| 2 보안그룹 | ✅ | `launch-wizard-10` 인바운드 80·443 `0.0.0.0/0` (PC에서 확인). 서버 ufw 는 꺼져 있음 |
| 3 Caddy | ✅ | Caddy 2.11.9, `/etc/caddy/Caddyfile` = 4-2 최종 설정. Let's Encrypt 인증서 자동 발급(2027-02-24까지, 자동 갱신). http → https 308. 임시 포트 확인 설정은 `/etc/caddy/Caddyfile.temp-portcheck` |
| 4 서비스 | ✅ | `mallang-api`(127.0.0.1:8100) enabled·active, 세 모델 + 결과 설명은 실제 Claude(`backend/.env` 게이트웨이, 이채욱 키 한도). 메모리 때문에 실기기용 18010 서버는 내림 |
| 5 IP 갱신 | ✅ | `/etc/cron.d/duckdns`(5분) + `/etc/duckdns/token`(root 600). 수동 1회 갱신 응답 `OK`. 응답 기록 `/var/log/duckdns.log` |
| 6 보호 | ✅ | `/api/v1/*` 만 전달(`/`·`/docs`·`/openapi.json` 404). 앱 접근 토큰: health 외 API는 `X-App-Token` 없으면 401 `UNAUTHORIZED` |
| 7 APK | ✅ 빌드 | `build/device/mallang-https-release.apk`(HTTPS 주소·앱 토큰 포함). 실기기 모바일 데이터 확인은 남음 |
| 8 모델 담당 | ⏳ | 각자 HTTPS 서버에서 모델 확인 |

검증(11-26): 서버에서 HTTPS 경유 `http_models_live_test`(합성 입력 5종, 앱 토큰 헤더) → CDT·음성·Q5 실제 모델 결과 + Claude 설명(provenance llm, 검사별 설명 5개) 28초. 원래 테스트는 고정 설명(mock) 기준이라 Claude 서버에서는 설명 대기 전에 `pending` 으로 끝난다(테스트 기대값 차이, 기능 문제 아님).

참고: 서버에 11-24 자동 업데이트로 다음 커널(1018)용 NVIDIA 모듈이 반쯤 설치된 채 남아 있다(`apt` 실행 시 dpkg 오류). 지금 커널(1017)의 GPU는 정상이다. 재부팅하면 1018로 올라가 GPU(Whisper)가 안 잡힐 수 있으니 재부팅 전에 확인한다.

| # | 담당 | 할 일 | 완료 확인 |
|---|---|---|---|
| 1 | 이채욱 | duckdns.org에 로그인해 서브도메인을 만든다(예: `mallang-brain`). IP는 15.164.95.14로 둔다. 토큰은 서버의 `/etc/duckdns/token`(root 600)에만 두고 채팅·저장소·BOARD에 적지 않는다 | `dig +short mallang-brain.duckdns.org` → 15.164.95.14 |
| 2 | 이정연 (AWS 콘솔) | 보안그룹 인바운드에 **TCP 80·443, 0.0.0.0/0**을 추가한다. 휴대폰은 모바일 데이터마다 IP가 달라서 전체 허용이 필요하다. SSH(22) 규칙은 그대로 둔다. 아래 4-1의 CloudShell 명령을 쓴다. 가능하면 탄력적 IP 연결 여부도 확인한다(서버를 껐다 켜도 IP 유지) | PC에서 `curl -I http://15.164.95.14` 가 연결됨(Caddy 설치 후) |
| 3 | 이채욱 | Caddy를 공식 apt 저장소로 설치하고 `/etc/caddy/Caddyfile`을 적용한다(4-2) | `curl https://mallang-brain.duckdns.org/api/v1/health` → `status: ok` |
| 4 | 이채욱 | 시연용 백엔드를 systemd 서비스 `mallang-api`(127.0.0.1:8100, 세 모델, `CDT_PRELOAD=1`)로 띄운다(4-3). 개인 개발 서버(8010–8041)와 섞이지 않는다 | `systemctl status mallang-api` active, 재부팅 후에도 자동 시작 |
| 5 | 이채욱 | IP 자동 갱신: DuckDNS 업데이트를 5분마다 실행한다(4-4). 서버를 껐다 켜서 IP가 바뀌어도 도메인이 따라간다 | 응답 `OK` |
| 6 | 이채욱 | 공개 전 최소 보호: Caddy는 `/api/v1/*`만 전달하고 `/docs`·`/openapi.json`은 404로 막는다. 앱 전용 접근 토큰(`X-App-Token`, 서버 `APP_ACCESS_TOKEN`·앱 `--dart-define`)을 추가한다 | 토큰 없는 요청 401, `/docs` 404 |
| 7 | 이채욱 | APK를 HTTPS 주소와 앱 토큰으로 빌드한다(4-5) | 휴대폰 모바일 데이터로 5종 검사 → 세 모델 결과 → 활동 |
| 8 | 김지웅·이정연·이희상 | 서비스로 띄운 서버에서 각자 모델이 도는지 확인한다(모델 경로·환경변수). 이정연은 Bedrock 권한이 생기면 `GUIDELINE_MODE=bedrock`으로 바꾼다 | 각 분석기 smoke 통과 |

예상 시간: 1–2단계 30분, 3–5단계 1시간, 6단계 반나절, 7–8단계 1시간.

## 4. 명령 모음

### 4-1. 보안그룹 80·443 열기 (이정연, AWS 콘솔 오른쪽 위 CloudShell)

```bash
REGION=ap-northeast-2
SG=$(aws ec2 describe-instances --region $REGION --filters Name=ip-address,Values=15.164.95.14 \
  --query 'Reservations[0].Instances[0].SecurityGroups[0].GroupId' --output text)
for p in 80 443; do
  aws ec2 authorize-security-group-ingress --region $REGION --group-id $SG \
    --ip-permissions "IpProtocol=tcp,FromPort=$p,ToPort=$p,IpRanges=[{CidrIp=0.0.0.0/0,Description=mallang-https}]" 2>&1 | grep -v Duplicate
done
aws ec2 describe-security-groups --region $REGION --group-ids $SG \
  --query 'SecurityGroups[0].IpPermissions[].{port:FromPort,cidr:IpRanges[].CidrIp}'
```

CloudShell이 막혀 있으면 콘솔에서 EC2 → 인스턴스 → 보안 탭 → 보안 그룹 → 인바운드 규칙 편집 순서로 들어가 HTTP(80)·HTTPS(443) 규칙을 `0.0.0.0/0`으로 추가한다. 수업 정책상 전체 허용이 안 되면 Cloudflare Tunnel(포트를 열지 않음)로 바꾸고 팀이 합의한다.

### 4-2. Caddy 설치와 설정 (이채욱, 서버)

```bash
sudo apt install --yes debian-keyring debian-archive-keyring apt-transport-https curl
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
sudo apt update && sudo apt install caddy
```

`/etc/caddy/Caddyfile`:

```caddy
mallang-brain.duckdns.org {
	request_body {
		max_size 15MB
	}
	@api path /api/v1/*
	handle @api {
		reverse_proxy 127.0.0.1:8100
	}
	handle {
		respond 404
	}
}
```

```bash
sudo caddy validate --config /etc/caddy/Caddyfile && sudo systemctl reload caddy
journalctl -u caddy -n 30 --no-pager      # certificate obtained successfully 확인
```

결과 조회 요청은 서버 안에서 모델을 돌려 최대 90초까지 걸릴 수 있다. Caddy의 `reverse_proxy`는 응답 시간을 기본으로 제한하지 않는다.

### 4-3. 시연용 백엔드 서비스 (이채욱, 서버) — 11-26 설치됨

`/etc/systemd/system/mallang-api.service` (요지):

```ini
[Service]
User=ubuntu
WorkingDirectory=/home/ubuntu/Mallang_brain
EnvironmentFile=-/home/ubuntu/Mallang_brain/backend/.env   # LLM 설정(mserve 와 같음)
EnvironmentFile=/etc/mallang/api.env                       # 뒤 파일이 우선: APP_ACCESS_TOKEN, REAL_ANALYZERS=cdt,speech,tmt_recall, CDT_PRELOAD=1
ExecStart=/home/ubuntu/Mallang_brain/backend/.venv/bin/python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8100 --no-access-log --log-level warning
Restart=on-failure
```

```bash
# 메모리: 18010 등 세 모델 서버를 먼저 내린 뒤
sudo systemctl enable --now mallang-api
curl -s http://127.0.0.1:8100/api/v1/health      # "analysis_mode":"mixed"
journalctl -u mallang-api -n 30 --no-pager
```

- 공용 폴더의 현재 코드를 실행한다. 코드를 바꾼 뒤에는 `sudo systemctl restart mallang-api`.
- 시연 중 다른 사람의 작업이 섞이는 게 걱정되면 GitHub `main`을 별도 폴더(예: `/home/ubuntu/deploy/Mallang_brain`)에 clone해서 그 폴더를 실행한다.
- **공용 폴더 코드를 바꿔도 서비스는 재시작 전까지 예전 코드로 돈다.** 백엔드를 고친 사람은 확인 후 `sudo systemctl restart mallang-api`(약 30초 동안 HTTPS 요청 실패).
- LLM: `backend/.env` 를 읽으므로 지금 설정(게이트웨이 Claude, 이채욱 키 한도)으로 결과 설명을 만든다. 비용을 막으려면 `/etc/mallang/api.env` 의 `GUIDELINE_MODE=mock` 주석을 풀고 재시작한다.
- 앱 토큰은 `/etc/mallang/api.env` 에만 있다. 바꾸면 APK도 다시 빌드한다.

### 4-4. DuckDNS IP 자동 갱신 (이채욱, 서버)

```bash
sudo install -d -m 700 /etc/duckdns
sudo bash -c 'umask 077; read -rs -p "DuckDNS token: " t; echo; printf %s "$t" > /etc/duckdns/token'
echo '*/5 * * * * root curl -fsS "https://www.duckdns.org/update?domains=mallang-brain&token=$(cat /etc/duckdns/token)&ip=" -o /var/log/duckdns.log' | sudo tee /etc/cron.d/duckdns
```

### 4-5. HTTPS APK 빌드 (이채욱, 서버)

```bash
cd /home/ubuntu/work/chaeuk/Mallang_brain
mlock claim .build "HTTPS APK"
flutter build apk --release --dart-define=ANALYSIS_MODE=http \
  --dart-define=API_BASE_URL=https://mallang-brain.duckdns.org \
  --dart-define=APP_ACCESS_TOKEN="$(sudo sed -n 's/^APP_ACCESS_TOKEN=//p' /etc/mallang/api.env)"
cp build/app/outputs/flutter-apk/app-release.apk build/device/mallang-https-release.apk
mlock release .build
```

토큰 값이 화면·기록에 남지 않게 위처럼 파일에서 바로 넣는다. 설치는 `adb install -r` 또는 APK 파일을 휴대폰에 옮겨 설치(adb reverse 불필요).

## 5. 보안·개인정보 점검

- 암호화는 Caddy(우리 서버)에서만 풀린다. 원본 그림·음성은 지금처럼 세션 메모리에만 두고 세션 종료·10분 만료 시 지운다.
- 공개 API에는 인증이 없다. 그래서 6단계(경로 제한·앱 토큰)를 공개 시연 전에 끝낸다. 앱 토큰은 APK에서 꺼낼 수 있으므로 "아무나 두드리는 것"을 막는 수준이다. 사용자 계정 인증은 별도 범위다.
- Caddy 로그에는 요청 경로만 남고 본문(검사 데이터)은 남지 않는다. 로그·BOARD·저장소에 토큰을 남기지 않는다.
- 서버 CPU 하나로 세 모델을 돌린다. 동시 사용자가 많으면 느려진다(Q5는 이미 줄을 세워 처리).

## 6. 지금(HTTPS 전) 실기기 테스트

무선 디버깅과 `adb reverse`로 연결한다. 전체 순서와 문제 해결: [13_DEVICE_APK_TEST](../docs/13_DEVICE_APK_TEST.md). HTTPS가 붙으면 그 문서의 3·4·6(통로) 단계가 빠지고, APK를 `API_BASE_URL=https://…`로 빌드해 설치만 하면 된다.

## 7. 학생 팩 도메인으로 전환 (2026-11-30) — 새 주소 `https://api.mallang-brain.app` 연결 완료

DuckDNS 대신 GitHub Student Developer Pack 의 무료 도메인(Name.com, 첫 1년)을 쓴다. GitHub 자체에는 DNS·백엔드 호스팅이 없다(Pages 는 정적 파일만). 서버는 지금 그대로(AWS·Caddy·mallang-api)이고 주소만 바뀐다. 앱 코드도 그대로다(주소는 빌드 때 `API_BASE_URL` 로만 들어가고, release 네트워크 설정은 도메인을 고정하지 않음) → APK 만 다시 빌드한다.

이름: 서버 주소는 `api.<도메인>`. 11-30 DNS 조회로 아직 안 쓰이는 후보 — `mallangbrain`·`mallang-brain` × .live .app .dev .studio .software .rocks .ninja .me .tech .site .online .space, `mallang.dev`·`mallang.live`. (`mallang.app`·`.me`·`.studio`·`.site` 는 사용 중.) 무료 TLD 목록은 Name.com 혜택 페이지에 로그인해서 확인한다.

| # | 담당 | 할 일 | 상태 |
|---|---|---|---|
| 1 | 이채욱 | education.github.com/pack → Name.com 혜택으로 도메인 등록, WHOIS 개인정보 보호 켜기. 계정 정보는 채팅·저장소에 적지 않는다 | ✅ `mallang-brain.app` (등록 2026-11-30, 만료 2027-11-30, 자동 갱신 켜짐 — 정가 결제). 등록자 이메일 인증 15일 안에 필요 |
| 2 | 이채욱 | Name.com DNS 에 A 레코드 `api` → 15.164.95.14, TTL 300 | ✅ 공용 DNS 6곳 일치 확인 |
| 3 | 이채욱(서버) | `tool/https/add_domain.sh --dry-run api.<도메인>` 로 확인 후 `tool/https/add_domain.sh api.<도메인>`. DuckDNS 이름 옆에 새 이름을 붙여 둘 다 받는다(예전 APK 계속 동작). DNS 확인 → Caddyfile 백업·검사·reload → 인증서 발급 → health 200 까지 한 번에 | ✅ 11-30 적용(백업 `/etc/caddy/Caddyfile.bak-20261130-014746`). Let's Encrypt 인증서 2027-02-28(자동 갱신), health 200, `/docs` 404, 토큰 없는 요청 401. DuckDNS 주소도 계속 200 |
| 4 | 이정연 / 이채욱 | IP 가 바뀔 때 대비 — 7-1 중 하나 | ⏳ |
| 5 | 이채욱 | 4-5 명령에서 `API_BASE_URL=https://api.<도메인>` 으로 APK 빌드(크기 ~64MB·libapp.so 확인) → 모바일 데이터로 실기기 확인 | ✅ 빌드 `build/device/mallang-release-20261130.apk`(64.0MB, libapp.so 3개, 새 주소 포함·duckdns 없음, 기존과 같은 서명). 실기기 확인 ⏳ |
| 6 | 이채욱(서버) | 팀 휴대폰이 모두 새 APK 가 된 뒤 DuckDNS 정리: Caddyfile 에서 `mallang-brain.duckdns.org,` 삭제 → validate·reload, `/etc/cron.d/duckdns`·`/etc/duckdns/token` 삭제 | ⏳ |

### 7-1. IP 바뀜 대비 (둘 중 하나)

DuckDNS 는 5분 cron 이 IP 를 따라갔다. 새 도메인 A 레코드는 고정이라 서버를 껐다 켜서 공인 IP 가 바뀌면 끊긴다.

**(가) 탄력적 IP — 추천.** 이정연, AWS 콘솔 CloudShell. 먼저 확인만:

```bash
REGION=ap-northeast-2
IID=$(aws ec2 describe-instances --region $REGION --filters Name=ip-address,Values=15.164.95.14 \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
aws ec2 describe-addresses --region $REGION --filters Name=instance-id,Values=$IID --query 'Addresses[].PublicIp'
```

`["15.164.95.14"]` 이면 이미 탄력적 IP → 할 일 없음. `[]` 이면 붙인다:

```bash
ALLOC=$(aws ec2 allocate-address --region $REGION --domain vpc --query AllocationId --output text)
aws ec2 associate-address --region $REGION --instance-id $IID --allocation-id $ALLOC
aws ec2 describe-addresses --region $REGION --allocation-ids $ALLOC --query 'Addresses[0].PublicIp' --output text
```

**붙이는 순간 서버 IP 가 새 값으로 바뀐다** → 4명의 SSH 접속 주소, Name.com A 레코드, 이 문서의 IP 를 새 값으로 바꾼다(DuckDNS 는 5분 안에 자동으로 따라감). 공인 IPv4 요금은 지금과 같고, 서버를 꺼 둔 동안에도 탄력적 IP 는 과금된다. 수업 계정 권한으로 안 되면 (나).

**(나) Name.com API 로 5분 갱신.** Name.com 계정에서 API 토큰을 만들어 서버 `/etc/namecom/`(root 600)에만 둔다. 갱신 스크립트(레코드 ID 조회 → IP 가 다를 때만 PUT)는 토큰이 생긴 뒤 실제 API 로 시험하며 만든다.

### 7-2. 주의

- 무료는 첫 1년. 만료되면 그 주소로 빌드한 APK 가 모두 끊긴다 → 만료 전에 갱신 여부를 정한다.
- `.app`·`.dev` 는 브라우저가 HTTPS 만 허용한다(HSTS preload). 우리는 HTTPS 만 쓰므로 문제없다.
- APK 에는 앱 토큰이 들어 있으므로 GitHub Releases 등에 공개로 올리지 않는다.
- (선택) 퀴즈 검토 사이트(`quiz-review-pages.yml`, GitHub Pages)에 `review.<도메인>` 을 붙이려면 저장소 소유 계정이 Settings → Pages 에서 설정하고, DNS 에 CNAME `review` → `<계정>.github.io` 를 넣는다.

## 8. 시연용 모바일 웹 (2026-11-30) — `https://api.mallang-brain.app`

발표 때 청중이 각자 휴대폰 브라우저로 여는 주소다. APK 설치 없이 같은 앱(Flutter 웹 빌드)이 실제 세 모델과 Claude 결과 설명을 쓴다. DNS 변경 없이 기존 주소의 `/`(전에는 404)에 웹을 얹었다.

```
휴대폰 브라우저 ──https://api.mallang-brain.app/──▶ Caddy ─┬─ /api/v1/* → mallang-api(127.0.0.1:8100, 세 모델)
                                                           └─ 나머지   → /var/www/mallang-web (웹 빌드 파일)
```

- **배포·갱신**: `tool/web/deploy_demo_web.sh` (이채욱, 서버). 공용 폴더 코드를 `/home/ubuntu/deploy/mallang-web/src` 로 복사해 빌드하므로 **배포 뒤 공용 폴더를 고쳐도 웹은 그대로**다. 반영하려면 다시 실행한다(약 1분, 끊김 없음). `--build` 는 빌드만.
- **백엔드와 맞추기**: 웹은 배포 시점 코드, 백엔드는 마지막 `sudo systemctl restart mallang-api` 시점 코드다. 백엔드를 바꿨으면 둘 다 한다. (11-30 09:00 재시작으로 TMT-B 조기 종료(v12)를 반영 — 그 전 8100 은 11-28 코드라 최신 앱의 조기 종료 제출을 거절했다.)
- **되돌리기**: 배포본은 `/var/www/mallang-web-releases/<시각>/`(최근 5개). `sudo ln -sfn /var/www/mallang-web-releases/<이전> /var/www/mallang-web`. 웹을 내리려면 Caddyfile 의 마지막 `handle { … }` 를 `respond 404` 로 되돌린다(백업 `/etc/caddy/Caddyfile.bak-20261130-085913`).
- **웹 설정**: `API_BASE_URL=same-origin`(같은 주소로 API 호출, CORS 불필요), 앱 토큰은 APK 와 같다. `web/` 폴더는 저장소에 없고 빌드 때 `flutter create` 로 만든 뒤 `tool/web/index.html`(제목 말랑뇌·불러오는 화면)·`manifest.json`·말랑이 아이콘으로 바꾼다. Caddy 는 `Cache-Control: no-cache`(재배포 즉시 반영), 압축, `.otf` 를 `font/otf` 로 표시(압축 1.57→1.08 MB).
- **첫 로딩**: 앱 JS 1.0 MB + 글꼴 4개 4.3 MB(압축) + CanvasKit(Google CDN). 서버 안 헤드리스 Chromium(390×844)에서 첫 화면 1초, 오류 없음.

### 8-1. 발표 때 안내

- QR 로 열게 한다: `build/demo/mallang-web-qr.png`·`.svg`. **카카오톡 등 앱 안 브라우저는 마이크가 막힐 수 있다** → 휴대폰 기본 카메라로 QR 을 찍어 Chrome·Safari 로 연다.
- 그림 설명·동물 이름 말하기는 마이크 허용이 필요하다. 거절했으면 화면의 "이 검사 건너뛰기".
- 결과 설명(Claude)은 10–20초 걸린다. 사람마다 1회 호출 → 이채욱 게이트웨이 키 한도에서 나간다. 비용을 막으려면 `/etc/mallang/api.env` 의 `GUIDELINE_MODE=mock` 주석을 풀고 재시작.

### 8-2. 주의

- 앱 토큰이 웹 JS 에 들어 있어 링크를 아는 사람은 API 를 직접 부를 수 있다(APK 와 같은 수준). 발표 뒤 웹을 내리거나 토큰을 바꾼다(토큰을 바꾸면 APK 도 다시 빌드).
- 동시 사용: 세션은 서버 메모리에 10분, 모델은 한 서버에서 돈다. 11-28–30 사이 mallang-api 최대 메모리 8.9 GB(서버 15 GB). 발표 중에는 다른 세 모델 서버(mweb·개인 8031 등)를 띄우지 않는 게 안전하다. 메모리가 터지면 systemd 가 다시 띄우지만 진행 중 세션은 사라진다.
- 서버에 남는 것: Caddy 접속 기록은 꺼져 있다(Caddyfile 에 `log` 없음). 그림·음성은 지금처럼 세션 메모리에만 있다.

## 출처

- Caddy Automatic HTTPS https://caddyserver.com/docs/automatic-https · 설치 https://caddyserver.com/docs/install
- DuckDNS 업데이트 규격 https://www.duckdns.org/spec.jsp · Public Suffix List https://publicsuffix.org/list/public_suffix_list.dat
- Let's Encrypt 6일·IP 인증서 정식 발급(2026-01-15) https://letsencrypt.org/2026/01/15/6day-and-ip-general-availability
- GitHub Student Developer Pack https://education.github.com/pack · Name.com 학생 팩 안내 https://www.name.com/support/articles/360036364834-signing-up-for-github-student-developer-pack · Name.com DNS API https://docs.name.com/api/v1/reference/dns/update-record
