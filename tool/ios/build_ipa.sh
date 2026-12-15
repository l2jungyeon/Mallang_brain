#!/usr/bin/env bash
# 아이폰 앱 만들기 — Mac(Xcode 설치)에서만 동작한다. Linux 서버에서는 iOS 빌드가 안 된다.
# 자세한 순서: project_resources/development_plan/15_IPHONE.md
#
#   bash tool/ios/build_ipa.sh unsigned   서명 없는 IPA → Sideloadly 등이 내 Apple ID 로 서명해 설치 (기본)
#   bash tool/ios/build_ipa.sh device     USB 로 연결한 아이폰에 바로 설치 (Xcode 에서 Team 지정 필요, 무료 Apple ID 가능)
#   bash tool/ios/build_ipa.sh adhoc      등록한 기기용 IPA (유료 Apple Developer 계정)
#   bash tool/ios/build_ipa.sh appstore   TestFlight·App Store 업로드용 IPA (유료 계정)
#
# 환경변수
#   APP_ACCESS_TOKEN  분석 서버 앱 토큰 (필수, ANALYSIS_MODE=mock 이면 불필요). 서버 /etc/mallang/api.env 에 있다:
#                     export APP_ACCESS_TOKEN="$(ssh <서버 별칭> "sudo sed -n 's/^APP_ACCESS_TOKEN=//p' /etc/mallang/api.env")"
#   API_BASE_URL      기본 https://api.mallang-brain.app
#   ANALYSIS_MODE     기본 http (서버 없이 데모 화면만: mock)
#   BUILD_NUMBER      TestFlight 에 다시 올릴 때마다 1씩 올린다 (기본: pubspec.yaml 의 +숫자)
set -euo pipefail

MODE=${1:-unsigned}
API_BASE_URL=${API_BASE_URL:-https://api.mallang-brain.app}
ANALYSIS_MODE=${ANALYSIS_MODE:-http}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT="$ROOT/build/ios/device"
STAMP=$(date +%Y%m%d-%H%M)

[ "$(uname)" = Darwin ] || { echo "iOS 빌드는 Mac 에서만 돼요 (Xcode 필요). Mac 이 없으면 15_IPHONE.md 의 GitHub Actions 방법을 쓰세요." >&2; exit 2; }
command -v xcodebuild >/dev/null || { echo "Xcode 가 없어요. App Store 에서 Xcode 설치 후 한 번 실행해 라이선스에 동의하세요." >&2; exit 2; }
if [ "$ANALYSIS_MODE" = http ] && [ -z "${APP_ACCESS_TOKEN:-}" ]; then
  echo "APP_ACCESS_TOKEN 이 비어 있어요. 위 설명대로 서버에서 받아 export 한 뒤 다시 실행하세요." >&2
  exit 2
fi

DEFINES=(--dart-define=ANALYSIS_MODE="$ANALYSIS_MODE" --dart-define=API_BASE_URL="$API_BASE_URL")
[ -n "${APP_ACCESS_TOKEN:-}" ] && DEFINES+=(--dart-define=APP_ACCESS_TOKEN="$APP_ACCESS_TOKEN")
[ -n "${BUILD_NUMBER:-}" ] && DEFINES+=(--build-number="$BUILD_NUMBER")

cd "$ROOT"
flutter pub get >/dev/null
mkdir -p "$OUT"

case "$MODE" in
  unsigned)
    flutter build ios --release --no-codesign "${DEFINES[@]}"
    tmp=$(mktemp -d)
    mkdir "$tmp/Payload"
    cp -R build/ios/iphoneos/Runner.app "$tmp/Payload/"
    (cd "$tmp" && zip -qry "$OUT/mallang-unsigned-$STAMP.ipa" Payload)
    rm -rf "$tmp"
    echo "완료: $OUT/mallang-unsigned-$STAMP.ipa  (서명 없음 — Sideloadly 로 Apple ID 서명 후 설치)"
    ;;
  device)
    echo "아이폰을 USB 로 연결하고 잠금 해제하세요. 처음이면 아이폰 설정 → 개인정보 보호 및 보안 → 개발자 모드 켜기."
    flutter run --release "${DEFINES[@]}"
    ;;
  adhoc | appstore)
    method=$([ "$MODE" = adhoc ] && echo ad-hoc || echo app-store)
    flutter build ipa --release --export-method "$method" "${DEFINES[@]}"
    ipa=$(ls -t build/ios/ipa/*.ipa | head -1)
    cp "$ipa" "$OUT/mallang-$MODE-$STAMP.ipa"
    echo "완료: $OUT/mallang-$MODE-$STAMP.ipa"
    [ "$MODE" = appstore ] && echo "TestFlight: Transporter 앱으로 위 파일을 올리거나 Xcode Organizer(build/ios/archive/Runner.xcarchive)에서 Distribute App."
    ;;
  *)
    echo "모드: unsigned | device | adhoc | appstore" >&2
    exit 2
    ;;
esac
