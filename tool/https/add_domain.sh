#!/usr/bin/env bash
# 말랑뇌 HTTPS 서버(Caddy)에 새 도메인 이름을 하나 더 붙인다. 설명: project_resources/development_plan/12_HTTPS_SERVER.md 7장.
#
#   tool/https/add_domain.sh --dry-run api.<도메인>   # 바꾸지 않고 DNS 상태·바뀔 Caddyfile·문법 검사만
#   tool/https/add_domain.sh api.<도메인>             # 실제 적용
#
# 순서: DNS가 이 서버를 가리키는지 확인 → /etc/caddy/Caddyfile 백업 → 첫 사이트 주소 줄에 새 이름 추가
#       → caddy validate(실패하면 백업으로 되돌림) → reload → HTTPS health 200 이 나올 때까지 확인(인증서 발급 포함).
# 기존 이름(mallang-brain.duckdns.org)은 그대로 둔다 → 예전 APK 도 계속 동작한다. 기존 이름을 빼는 건 따로(7장 6단계).
set -euo pipefail

dry_run=0
if [[ ${1:-} == --dry-run ]]; then dry_run=1; shift; fi
domain=${1:-}
if ! [[ $domain =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]; then
  echo "사용: $0 [--dry-run] api.<도메인>   (소문자 도메인 이름)" >&2
  exit 2
fi

caddyfile=/etc/caddy/Caddyfile
server_ip=$(curl -fsS --max-time 5 https://checkip.amazonaws.com)

# 1) DNS — 이 서버의 DNS 캐시는 등록 전 조회한 '없음'을 기억할 수 있어 공용 DNS 에 직접 묻는다.
#    A 레코드든 CNAME(→ mallang-brain.duckdns.org)이든 최종 IP 가 전부 이 서버여야 한다.
dns_ips=$( { dig +short A "$domain" @1.1.1.1 || dig +short A "$domain" @8.8.8.8; } 2>/dev/null | grep -E '^[0-9.]+$' || true)
if [[ -z $dns_ips ]]; then
  dns_state="아직 없음"
elif [[ $(sort -u <<<"$dns_ips") == "$server_ip" ]]; then
  dns_state=ok
else
  dns_state="다른 곳을 가리킴: $(tr '\n' ' ' <<<"$dns_ips")"
fi
echo "DNS  $domain → ${dns_ips//$'\n'/ } (이 서버 $server_ip) : $dns_state"
if [[ $dns_state != ok && $dry_run == 0 ]]; then
  echo "중단: DNS 에 A 레코드 '$domain → $server_ip' 를 먼저 넣고, 몇 분 뒤 다시 실행하세요. 바꾼 것 없음." >&2
  exit 1
fi

# 2) 새 Caddyfile 만들기 — 주석이 아닌 첫 '<주소> {' 줄 끝에 ', <새 이름>' 을 붙인다.
domain_re=${domain//./\\.}
if sudo grep -qE "^[^#]*(^|[ ,])${domain_re}([ ,]|[[:space:]]*\\{)" "$caddyfile"; then
  echo "Caddyfile 에 이미 $domain 이 있음 — 설정은 그대로, 확인만 합니다."
  changed=0
else
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  sudo awk -v d="$domain" '
    !done && /^[^#[:space:]].*\{[[:space:]]*$/ { sub(/[[:space:]]*\{[[:space:]]*$/, ", " d " {"); done = 1 }
    { print }
    END { if (!done) exit 3 }' "$caddyfile" >"$tmp" || { echo "중단: 사이트 주소 줄을 못 찾음. 바꾼 것 없음." >&2; exit 1; }
  echo "--- 바뀔 내용"
  sudo diff "$caddyfile" "$tmp" || true
  if ! sudo caddy validate --config "$tmp" --adapter caddyfile >/dev/null 2>&1; then
    echo "중단: 새 설정이 caddy validate 를 통과하지 못함. 바꾼 것 없음." >&2
    sudo caddy validate --config "$tmp" --adapter caddyfile 2>&1 | tail -n 5 >&2
    exit 1
  fi
  echo "caddy validate 통과"
  changed=1
fi

if [[ $dry_run == 1 ]]; then
  echo "(--dry-run: 여기까지. 서버 설정은 바꾸지 않음)"
  exit 0
fi

# 3) 적용 — 백업 후 교체, reload 실패 시 되돌림.
if [[ $changed == 1 ]]; then
  backup=$caddyfile.bak-$(date +%Y%m%d-%H%M%S)
  sudo cp -p "$caddyfile" "$backup"
  sudo install -m 644 -o root -g root "$tmp" "$caddyfile"
  if ! sudo systemctl reload caddy; then
    sudo cp -p "$backup" "$caddyfile"
    sudo systemctl reload caddy || true
    echo "중단: caddy reload 실패 → 원래 설정으로 되돌림($backup)" >&2
    exit 1
  fi
  echo "적용함 (백업 $backup)"
fi

# 4) 인증서 발급·전달 확인 — curl 이 인증서를 검증하므로 200 이면 HTTPS 까지 정상.
for _ in $(seq 1 24); do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "https://$domain/api/v1/health" || true)
  [[ $code == 200 ]] && break
  sleep 5
done
if [[ $code != 200 ]]; then
  echo "아직 https://$domain/api/v1/health 가 200 이 아님(마지막 $code). 인증서 기록: sudo journalctl -u caddy -n 40 --no-pager" >&2
  exit 1
fi
echo "완료: https://$domain/api/v1/health → 200 (Let's Encrypt 인증서 정상)"
echo "다음: 12_HTTPS_SERVER.md 4-5 명령에서 API_BASE_URL=https://$domain 로 APK 를 다시 빌드한다."
