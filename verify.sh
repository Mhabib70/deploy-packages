#!/usr/bin/env bash
# ============================================================
# verify.sh — راستی‌آزمایی پس از استقرار (روی سرور اجرا کنید)
#   bash verify.sh
# ============================================================
set -uo pipefail
cd "$(dirname "$0")"
# shellcheck disable=SC1091
source ./deploy.env

fail=0

echo "── ۱) سلامت از داخل ──"
c1="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${CONTAINER_PORT}/api/bootstrap" --max-time 8 || echo 000)"
echo "  /api/bootstrap: ${c1}  $([ "${c1}" = 200 ] && echo ✔ || { echo ✖; fail=1; })"
c2="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${CONTAINER_PORT}/api/health" --max-time 8 || echo 000)"
echo "  /api/health   : ${c2}  $([ "${c2}" = 200 ] && echo ✔ || { echo ✖; fail=1; })"

echo "── ۲) نسخهٔ وب (webVersion از BUILD_ID) ──"
web="$(curl -s "${PUBLIC_APP_VERSION}" --max-time 8)"
echo "  ${web}"
echo "${web}" | grep -q '"webVersion":""' && { echo "  ✖ webVersion خالی است — .next/BUILD_ID در مسیر اجرا نیست"; fail=1; }
echo "${web}" | grep -q '"webVersion":"[^"]' && echo "  ✔ webVersion پر است — به‌روزرسانی خودکار وب فعال"

echo "── ۳) ایتا: تنظیم دیتابیسی یا env ──"
if docker exec "$(docker ps --format '{{.Names}}' | grep -i bashar | head -1)" printenv 2>/dev/null | grep -q '^BASHAR_EITAA_TOKEN='; then
  echo "  ✔ BASHAR_EITAA_TOKEN داخل کانتینر موجود است"
else
  echo "  ⚠ توکن داخل کانتینر نیست — از پنل ادمین (رسانه‌های بیرونی) تنظیم کنید یا env را با deploy.sh کامل کنید"
fi

echo "── ۴) فید خبر ──"
f="$(curl -s "http://127.0.0.1:${CONTAINER_PORT}/api/news/feed?take=2" --max-time 8 | head -c 200)"
echo "  ${f}"
[ -n "${f}" ] && echo "  ✔ فید پاسخ می‌دهد"

echo "── ۵) بک‌آپ خودکار ──"
crontab -l 2>/dev/null | grep -q backup-db.sh && echo "  ✔ کرن‌جاب بک‌آپ فعال است" || { echo "  ⚠ کرن‌جاب بک‌آپ پیدا نشد (docs/backup.md)"; }
ls -t /www/wwwroot/vodda/bashar/backups/*.db* 2>/dev/null | head -1 | xargs -r ls -lh 2>/dev/null | awk '{print "  آخرین بک‌آپ:", $9, $5}'

echo "── ۶) env های زیرساختی (فقط نام — بدون چاپ مقدار) ──"
for v in SESSION_SECRET SUPER_ADMIN_PHONE SENTRY_DSN VAPID_PUBLIC_KEY FIREBASE_PROJECT_ID; do
  grep -q "^${v}=" "${SERVER_ENV}" 2>/dev/null && echo "  ✔ ${v}: موجود" || echo "  ⚠ ${v}: در env سرور نیست (اختیاری/فقط گزارش)"
done

echo
[ "${fail}" = 0 ] && echo "═══ نتیجه: بدون خطای الزامی ✔ ═══" || echo "═══ نتیجه: حداقل یک چک الزامی شکست خورد ✖ ═══"
exit "${fail}"
