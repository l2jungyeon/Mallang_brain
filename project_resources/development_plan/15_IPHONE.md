# 15. 아이폰 배포 (2026-12-03)

아이폰 앱 파일(.ipa)은 **Mac 의 Xcode 로만** 만들 수 있다. 이 서버(Linux)에서는 iOS 빌드가 안 된다.
그래서 서버에서는 iOS 설정과 빌드 스크립트까지 준비해 두었고, 실제 빌드는 Mac 또는 GitHub 의 macOS 러너에서 한다.

## 0. 어떤 방법을 쓸까

| 상황 | 방법 | 설치 유지 |
|---|---|---|
| Mac·Apple 계정 없음, 지금 바로 | **웹**: 아이폰 Safari 로 `https://api.mallang-brain.app` → 공유 → **홈 화면에 추가** | 계속 (서버가 켜져 있는 동안) |
| Mac 없음, 무료 Apple ID | 2장: GitHub Actions 로 서명 없는 IPA → Sideloadly 로 서명·설치 | 7일 (지나면 다시 설치) |
| Mac 있음, 무료 Apple ID | 3장: `bash tool/ios/build_ipa.sh device` (USB 연결 아이폰에 바로 설치) | 7일 |
| 유료 Apple Developer(연 $99) | 4장: `bash tool/ios/build_ipa.sh appstore` → TestFlight | 90일, 링크로 여러 명 |

여러 명(청중·심사위원)에게 나눠 주려면 웹 또는 TestFlight 만 현실적이다. 무료 Apple ID 설치는 그 Apple ID 를 쓰는 사람 기기에만 된다.

## 1. 이미 해 둔 iOS 설정 (서버)

- `ios/Runner/Info.plist`: 앱 이름 **말랑뇌**, 마이크 권한 문구(`NSMicrophoneUsageDescription`), 한국어(`CFBundleLocalizations`), 아이폰 세로 고정, 수출 암호화 없음(`ITSAppUsesNonExemptEncryption=false`, HTTPS 만 사용 — TestFlight 업로드 때 질문 생략).
- 마이크 권한: `permission_handler` 는 Swift Package Manager(Flutter 기본)일 때 Info.plist 의 마이크 문구를 보고 마이크 검사를 켠다. 앱 코드(`platform_audio_io.dart`)도 전에는 Android 에서만 마이크를 요청했는데, 이제 iOS 에서도 요청한다.
- 번들 ID: `com.example.mallangBrain` → **`app.mallang-brain.ios`** (Apple 은 `com.example` 로 서명하지 못하게 막아 둠). Android 패키지 ID 는 그대로.
  무료 Apple ID 로 둘 이상이 같은 ID 를 등록하려 하면 두 번째 사람은 "not available" 오류가 난다 → Xcode → Runner → Signing & Capabilities 에서 끝에 이름을 붙여 바꾼다(예: `app.mallang-brain.ios.chaeuk`).
- 앱 아이콘: Android 와 같은 말랑이. 다시 만들기는 `tool/app_icon/render_app_icon_test.dart` 맨 위 설명(iOS 두 줄).
- 빌드 설정: `ANALYSIS_MODE=http`, `API_BASE_URL=https://api.mallang-brain.app`, `APP_ACCESS_TOKEN`(APK 와 같은 토큰).

## 2. Mac 없이: GitHub Actions + Sideloadly

1. (처음 한 번, 저장소 관리 권한 필요) GitHub 저장소 → Settings → Secrets and variables → Actions → **New repository secret** → 이름 `APP_ACCESS_TOKEN`, 값은 서버에서 `sudo sed -n 's/^APP_ACCESS_TOKEN=//p' /etc/mallang/api.env` 로 본 값.
2. 지금 코드를 GitHub 에 올린다(커밋·푸시 — 워크플로는 GitHub 에 있는 코드로 빌드한다). `.github/workflows/ios-unsigned-ipa.yml` 도 같이 올라가야 한다.
3. Actions → **iOS unsigned IPA** → Run workflow (`http`). 약 15–25분.
4. 끝난 실행 화면 아래 Artifacts 의 `mallang-ios-unsigned` 를 받아 압축을 풀면 `.ipa`.
5. PC 에 **Sideloadly** 설치(Windows 는 Apple 홈페이지의 iTunes·iCloud 도 필요) → 아이폰 USB 연결 → IPA 끌어 넣기 → Apple ID 입력 → Start.
6. 아이폰: 설정 → 일반 → VPN 및 기기 관리 → 내 Apple ID 신뢰. iOS 16 이상은 설정 → 개인정보 보호 및 보안 → **개발자 모드** 켜기(재시동).
7. 7일 뒤 앱이 안 열리면 5번을 다시 한다.

주의: IPA 안에 앱 토큰이 들어간다(APK 와 같은 수준). 저장소가 공개면 아티팩트를 받는 사람이 꺼낼 수 있다 — 아티팩트는 7일 뒤 자동 삭제.

## 3. Mac 이 있을 때

```bash
# Mac 터미널, 저장소를 받은 폴더에서 (Flutter 3.47.5·Xcode 설치)
export APP_ACCESS_TOKEN="$(ssh <서버 별칭> "sudo sed -n 's/^APP_ACCESS_TOKEN=//p' /etc/mallang/api.env")"
open ios/Runner.xcworkspace      # 처음 한 번: Runner → Signing & Capabilities → Team 에 내 Apple ID
bash tool/ios/build_ipa.sh device    # USB 로 연결한 아이폰에 설치
bash tool/ios/build_ipa.sh unsigned  # 또는 서명 없는 IPA → build/ios/device/
```

## 4. TestFlight (유료 계정)

1. App Store Connect → 앱 → 새 앱(번들 ID `app.mallang-brain.ios`).
2. Mac: `BUILD_NUMBER=2 bash tool/ios/build_ipa.sh appstore` (올릴 때마다 숫자 +1) → Transporter 앱으로 `build/ios/device/mallang-appstore-*.ipa` 업로드.
3. TestFlight → 내부 테스터(팀원, 심사 없음) 또는 외부 테스터(공개 링크, 첫 빌드는 짧은 베타 심사).

## 5. 아직 확인 못 한 것

- 실제 아이폰에서 한 번도 돌려 보지 않았다(서버에서 iOS 빌드 불가). 특히 녹음(16 kHz WAV), 안내 음성 재생 뒤 녹음, 손가락 시계 그리기, 노치·홈 바 여백.
- GitHub Actions 워크플로는 아직 실행해 보지 않았다(푸시 전).
- 웹(홈 화면에 추가) 방식의 아이폰 Safari 마이크도 실기기 미확인.
