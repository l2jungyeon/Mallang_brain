#!/usr/bin/env bash
# 시연용 모바일 웹 배포 — 공용 폴더의 지금 코드를 고정 복사본으로 웹 빌드해
# https://api.mallang-brain.app/ 에 올린다. (12_HTTPS_SERVER.md 8장)
#
#   tool/web/deploy_demo_web.sh            빌드 → 배포 → 확인
#   tool/web/deploy_demo_web.sh --build    빌드만 (배포 안 함)
#
# - API 는 같은 주소의 /api/v1/* (Caddy → mallang-api, 127.0.0.1:8100). 웹은 API_BASE_URL=same-origin.
#   백엔드 코드를 바꿨으면 웹과 맞추려고 `sudo systemctl restart mallang-api` 도 한다(약 1분 동안 분석 실패).
# - 앱 토큰은 /etc/mallang/api.env 에서 바로 넣는다(화면·기록에 안 남김). 웹 JS 안에 들어가므로
#   링크를 아는 사람은 꺼낼 수 있다(APK 와 같은 수준 — "아무나 두드리는 것"만 막음).
# - 배포본: /var/www/mallang-web-releases/<시각>/, 지금 버전: /var/www/mallang-web (심볼릭 링크를 한 번에 바꿔 끊김 없음).
#   되돌리기: sudo ln -sfn /var/www/mallang-web-releases/<이전 시각> /var/www/mallang-web
set -euo pipefail

SRC=/home/ubuntu/Mallang_brain
WORK=/home/ubuntu/deploy/mallang-web
REL_ROOT=/var/www/mallang-web-releases
LIVE=/var/www/mallang-web
URL=https://api.mallang-brain.app
HERE=$(cd "$(dirname "$0")" && pwd)
STAMP=$(date +%Y%m%d-%H%M%S)
BUILD_ONLY=0
[ "${1:-}" = "--build" ] && BUILD_ONLY=1

. /etc/profile.d/mallang-tools.sh 2>/dev/null || true

echo "[1/4] 지금 코드 복사 → $WORK/src"
mkdir -p "$WORK/src"
rsync -a --delete \
  --exclude /build --exclude .dart_tool --exclude /.git --exclude /web \
  --exclude /backend --exclude /project_resources \
  "$SRC/" "$WORK/src/"
cd "$WORK/src"
git -C "$SRC" log -1 --format='      기준 커밋 %h (%cd) + 작업 중 변경 포함' --date=format:'%m-%d %H:%M' || true

echo "[2/4] web 폴더 준비 (말랑뇌 제목·아이콘·불러오는 화면)"
rm -rf web
flutter create . --platforms web --project-name mallang_brain >/dev/null
cp "$HERE/index.html" web/index.html
cp "$HERE/manifest.json" web/manifest.json
cp android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png web/icons/Icon-192.png
cp android/app/src/main/res/mipmap-xhdpi/ic_launcher.png web/favicon.png

echo "[3/4] 웹 빌드 (1–2분, 실제 모델 서버 연결)"
TOKEN=$(sudo sed -n 's/^APP_ACCESS_TOKEN=//p' /etc/mallang/api.env)
[ -n "$TOKEN" ] || { echo "앱 토큰을 /etc/mallang/api.env 에서 못 읽었어요" >&2; exit 1; }
flutter build web --release --no-wasm-dry-run \
  --dart-define=ANALYSIS_MODE=http \
  --dart-define=API_BASE_URL=same-origin \
  --dart-define=APP_ACCESS_TOKEN="$TOKEN" 2>&1 | grep -E "Built|Error|error" || true
[ -s build/web/main.dart.js ] || { echo "웹 빌드 실패 (build/web/main.dart.js 없음)" >&2; exit 1; }
grep -qF "$TOKEN" build/web/main.dart.js || { echo "앱 토큰이 빠진 빌드" >&2; exit 1; }
unset TOKEN
echo "      빌드 $(du -sh build/web | cut -f1) — $WORK/src/build/web"
[ "$BUILD_ONLY" = 1 ] && { echo "빌드만 했어요 (--build)."; exit 0; }

echo "[4/4] 배포 → $LIVE"
sudo install -d -m 755 "$REL_ROOT"
sudo cp -r build/web "$REL_ROOT/$STAMP"
sudo chmod -R a+rX "$REL_ROOT/$STAMP"
sudo ln -sfn "$REL_ROOT/$STAMP" "$LIVE.next"
sudo mv -Tf "$LIVE.next" "$LIVE"
# 최근 5개만 남긴다.
ls -1d "$REL_ROOT"/*/ 2>/dev/null | sort | head -n -5 | xargs -r sudo rm -rf

code() { curl -s -o /dev/null -w "%{http_code}" "$@"; }
page=$(code "$URL/")
js=$(code "$URL/main.dart.js")
health=$(curl -s "$URL/api/v1/health" | grep -o '"status":"[a-z]*"' || true)
echo "      $URL/  → $page,  main.dart.js → $js,  API health → ${health:-응답 없음}"
[ "$page" = 200 ] && [ "$js" = 200 ] || { echo "웹 주소 확인 실패 — Caddyfile 의 handle 블록(12_HTTPS_SERVER.md 8장)을 확인하세요" >&2; exit 1; }
echo "완료: $URL  (배포본 $REL_ROOT/$STAMP)"
