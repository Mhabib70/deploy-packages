#!/usr/bin/env bash
# ============================================================
# eitaa-test.sh — تست توکن ربات ایتا (از هر جایی قابل اجراست)
#   bash eitaa-test.sh                       ← مقادیر از deploy.env
#   bash eitaa-test.sh "TOKEN" "@channel"    ← یا دستی
# ============================================================
set -euo pipefail
cd "$(dirname "$0")"
TOKEN="${1:-}"
CHANNEL="${2:-}"
if [ -z "${TOKEN}" ] || [ -z "${CHANNEL}" ]; then
  # shellcheck disable=SC1091
  source ./deploy.env
  TOKEN="${BASHAR_EITAA_TOKEN}"
  CHANNEL="${BASHAR_EITAA_CHANNEL}"
fi
echo "→ ارسال پیام آزمایشی به ${CHANNEL} ..."
RES="$(curl -s -m 20 -X POST "https://eitaayar.ir/api/${TOKEN}/sendMessage" \
  -H "Content-Type: application/json" \
  -d "{\"chat_id\":\"${CHANNEL}\",\"text\":\"✅ پیام آزمایشی استقرار — اتصال کانال ایتا تأیید شد (خبرگزاری بسیج رشت)\"}")"
echo "${RES}" | python3 -c "
import sys, json
r = json.load(sys.stdin)
print('✔ ok=true — پیام در کانال تحویل شد. message_id =', r['result']['message_id']) if r.get('ok') else print('✖ خطا:', r)
" && exit 0 || exit 1
