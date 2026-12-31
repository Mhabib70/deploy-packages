#!/usr/bin/env bash
# ============================================================
# vodda-verify.sh — راستی‌آزمایی وُدّا پس از دیپلوی (از هر جایی)
#   bash vodda-verify.sh
# به‌روزرسانی: مسیر API به /api/v1/teachers اصلاح شد (مسیر زندهٔ بک‌اند)،
#   پارامتر-سازگاری available اضافه شد، و چک PWA (PR #21 / هَد 440f6e0) اضافه شد.
# منطق: اول https دامنه (CDN آروان)؛ اگر از شبکهٔ فعلی در دسترس نبود،
#       خودکار با Host-header مستقیم به مبدأ (80.91.208.240) می‌رود.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")"
# shellcheck disable=SC1091
source ./deploy.env

ORIGIN="${VODDA_SERVER_IP:-80.91.208.240}"
fail=0
say() { echo "  $1"; }

# fetch <host> <path> — خروجی: پاسخ یا خالی
fetch() {
  local host="$1" path="$2" out=""
  out="$(curl -sm 12 "https://${host}${path}" 2>/dev/null)"
  if [ -z "$out" ]; then
    out="$(curl -sm 12 -H "Host: ${host}" "http://${ORIGIN}${path}" 2>/dev/null)"
    [ -n "$out" ] && say "  (مسیر: مستقیم از مبدأ — CDN از این شبکه در دسترس نبود)"
  fi
  echo "$out"
}
# code <host> <path>
code() {
  local host="$1" path="$2" c=""
  c="$(curl -sm 12 -o /dev/null -w '%{http_code}' "https://${host}${path}" 2>/dev/null)"
  [ -z "$c" ] && c="000"
  if [ "$c" = "000" ]; then
    c="$(curl -sm 12 -o /dev/null -w '%{http_code}' -H "Host: ${host}" "http://${ORIGIN}${path}" 2>/dev/null)"
    [ -z "$c" ] && c="000"
    [ "$c" != "000" ] && say "  (مسیر: مستقیم از مبدأ)"
  fi
  echo "$c"
}

echo "── ۱) وُدّا وب ──"
t="$(fetch vodda.ir / | grep -o '<title>[^<]*</title>' | head -1)"
[ -n "$t" ] && say "vodda.ir: $t ✔" || { say "vodda.ir: بدون پاسخ ✖"; fail=1; }

echo "── ۲) صفحهٔ جذب استاد (کامیت 59ad769) ──"
t2="$(fetch vodda.ir /teaching | grep -o '<title>[^<]*</title>' | head -1)"
if [ -n "$t2" ] && echo "$t2" | grep -q "تدریس"; then
  say "vodda.ir/teaching: $t2 ✔"
else
  say "/teaching: صفحهٔ جدید نیست ($t2) ✖ — کد جدید هنوز دیپلوی نشده است"
  fail=1
fi

echo "── ۳) API (بک‌اند Go — api.vodda.ir؛ مسیر زندهٔ /api/v1) ──"
c3="$(code api.vodda.ir /api/v1/teachers?take=1)"
case "$c3" in 200) say "api.vodda.ir/api/v1/teachers: 200 ✔";; 000) say "api: در دسترس نیست از این شبکه (⚠ فقط گزارش)";; *) say "api.vodda.ir/api/v1/teachers: کد $c3 (⚠ فقط گزارش)";; esac
# چک پارامترهای سازگار (کامیت 0ad79b7): هر دو نام باید پاسخ بدهند
c3b="$(code api.vodda.ir '/api/v1/teachers?take=1&available=true')"
say "param available=true: کد $c3b $([ "$c3b" = 200 ] && echo '✔ (کد جدید پارامتر-سازگار است)' || echo '⚠ فقط گزارش')"

echo "── ۴) اپ ──"
c4="$(code app.vodda.ir /)"
case "$c4" in 200|301|302|308) say "app.vodda.ir: کد $c4 ✔";; 000) say "app.vodda.ir: در دسترس نیست از این شبکه (⚠ فقط گزارش)";; *) say "app.vodda.ir: کد $c4 ✖"; fail=1;; esac

echo "── ۵) منافسه ──"
t3="$(fetch monafeseh.ir / | grep -o '<title>[^<]*</title>' | head -1)"
[ -n "$t3" ] && say "monafeseh.ir: $t3 ✔" || say "monafeseh.ir: بدون پاسخ از این شبکه (⚠ فقط گزارش)"

echo "── ۶) sitemap و robots (SEO — کامیت 708ad55) ──"
s="$(code vodda.ir /sitemap.xml)"; r="$(code vodda.ir /robots.txt)"
say "sitemap.xml: $s  robots.txt: $r  $([ "$s" = 200 ] && [ "$r" = 200 ] && echo ✔ || echo ⚠)"

echo "── ۷) PWA — مانیفست و service worker (PR #21 — هَد 440f6e0) ──"
m="$(code app.vodda.ir /manifest.webmanifest)"; sw="$(code app.vodda.ir /sw.js)"
say "manifest.webmanifest: $m  sw.js: $sw  $([ "$m" = 200 ] && [ "$sw" = 200 ] && echo '✔ (کد جدید PWA زنده است)' || echo '⚠ فقط گزارش — کد جدید دیپلوی نشده')"

echo
[ "$fail" = 0 ] && echo "═══ وُدّا: بدون خطای الزامی ✔ ═══" || echo "═══ وُدّا: حداقل یک چک الزامی شکست خورد ✖ ═══"
exit "$fail"
