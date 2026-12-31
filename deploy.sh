#!/usr/bin/env bash
# ============================================================
# deploy.sh — استقرار کامل bashar-news-agency روی سرور
# این اسکریپت باید **روی خود سرور** (80.91.208.240) اجرا شود:
#   bash deploy.sh
# فایل‌های هم‌پوشه لازم: deploy.env و deploy.json
# منطق: بک‌آپ تصویر ← pull کد ← بیلد migrator+prod ← مهاجرت دیتابیس ←
#       بازسازی کانتینر ← چک سلامت. هیچ env یا دیتایی حذف نمی‌شود.
# ============================================================
set -euo pipefail
cd "$(dirname "$0")"

# ── ۰) تنظیمات ──────────────────────────────────────────────
# shellcheck disable=SC1091
source ./deploy.env

echo "▶ پروژه: bashar-news-agency — سرور ${DEPLOY_IP} — پوشهٔ ${APP_DIR}"

# ── ۱) بررسی مسیر درست (نه پروژهٔ دیگر!) ─────────────────────
cd "${APP_DIR}"
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "✖ ${APP_DIR} یک clone گیت نیست."
  echo "  راه‌حل: git clone \"${GIT_REPO_TOKEN_URL}\" ${APP_DIR} --branch ${GIT_BRANCH}"
  echo "  سپس deploy.sh را دوباره اجرا کنید."
  exit 1
fi
REMOTE_URL="$(git remote get-url origin 2>/dev/null || echo '')"
echo "  remote: ${REMOTE_URL}"
case "${REMOTE_URL}" in
  *bashar-news-agency*) echo "  ✔ ریپوی درست است" ;;
  *) echo "✖ remote origin به bashar-news-agency اشاره نمی‌کند — توقف برای امنیت دیگر پروژه‌ها"; exit 1 ;;
esac

# ── ۲) بک‌آپ تصویر فعلی (برای rollback) ──────────────────────
BACKUP_TAG="${IMAGE_BACKUP_PREFIX}-$(date +%Y%m%d-%H%M)"
docker tag "${IMAGE_PROD}" "${BACKUP_TAG}" 2>/dev/null || true
echo "  بک‌آپ تصویر: ${BACKUP_TAG} (در صورت خطا با rollback.md برگردید)"

# ── ۳) به‌روزرسانی کد ────────────────────────────────────────
echo "▶ ۳) git pull ..."
git fetch origin
git checkout "${GIT_BRANCH}"
if git remote get-url origin | grep -q "^https://github.com/" ; then
  # اگر URL توکن‌دار نیست، برای pull از URL توکن‌دار موقت استفاده می‌کنیم
  git pull "${GIT_REPO_TOKEN_URL}" "${GIT_BRANCH}" 2>/dev/null \
    || git pull origin "${GIT_BRANCH}"
else
  git pull origin "${GIT_BRANCH}"
fi
if git log --oneline -20 | grep -q "${REQUIRED_COMMIT}"; then
  echo "  ✔ کامیت الزامی ${REQUIRED_COMMIT} موجود است"
else
  echo "✖ کامیت ${REQUIRED_COMMIT} در history نیست — احتمالاً ریپوی اشتباه؛ توقف"; exit 1
fi

# ── ۴) بیلد تصاویر ──────────────────────────────────────────
echo "▶ ۴) docker build (چند دقیقه طول می‌کشد) ..."
docker builder prune -f >/dev/null 2>&1 || true
cd "${HOST_ROOT}"
docker build -q -t "${IMAGE_MIGRATOR}" bashar
docker build --target runner -q -t "${IMAGE_PROD}" bashar
echo "  ✔ بیلد کامل شد"

# ── ۵) مهاجرت دیتابیس (فقط اضافه‌کردنی — دیتا دست نمی‌خورد) ───
echo "▶ ۵) prisma db push روی حجم واقعی ..."
docker run --rm -v "${DB_VOLUME}:/app/db" -e "DATABASE_URL=${DB_PATH_IN_CONTAINER}" "${IMAGE_MIGRATOR}" 2>&1 | tail -4

# ── ۶) بازسازی کانتینر ──────────────────────────────────────
echo "▶ ۶) docker compose up ..."
cd "${HOST_ROOT}"
docker compose -f "${COMPOSE_FILE}" up -d bashar 2>&1 | tail -3

# ── ۷) چک سلامت ─────────────────────────────────────────────
echo "▶ ۷) انتظار برای سلامت سرویس ..."
ok=""
for i in $(seq 1 20); do
  code="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${CONTAINER_PORT}/api/bootstrap" --max-time 5 || echo 000)"
  if [ "${code}" = "200" ]; then ok=1; echo "  ✔ سرویس سالم پس از ~$((i*6)) ثانیه"; break; fi
  sleep 6
done
if [ -z "${ok}" ]; then
  echo "✖ سرویس سالم نشد! برای برگشت: docker tag ${BACKUP_TAG} ${IMAGE_PROD} && cd ${HOST_ROOT} && docker compose -f ${COMPOSE_FILE} up -d bashar"
  exit 1
fi

# ── ۸) اضافه‌کردن fallback ایتا به env سرور (اگر نبود) ────────
if [ -f "${SERVER_ENV}" ]; then
  grep -q '^BASHAR_EITAA_TOKEN=' "${SERVER_ENV}" || echo "BASHAR_EITAA_TOKEN=${BASHAR_EITAA_TOKEN}" >> "${SERVER_ENV}"
  grep -q '^BASHAR_EITAA_CHANNEL=' "${SERVER_ENV}" || echo "BASHAR_EITAA_CHANNEL=${BASHAR_EITAA_CHANNEL}" >> "${SERVER_ENV}"
  # کانتینر متغیرها را از env_file می‌خواند؛ اگر compose از ${HOST_ROOT}/.env استفاده می‌کند:
  docker compose -f "${COMPOSE_FILE}" up -d bashar 2>&1 | tail -2
  echo "  ✔ env ایتا بررسی/تکمیل شد (مقادیر موجود دست نخورده‌اند)"
else
  echo "  ⚠ ${SERVER_ENV} پیدا نشد — تنظیم ایتا را از پنل ادمین انجام دهید"
fi

echo
echo "═══════════════ DEPLOY DONE ═══════════════"
echo "گام‌های بعدی (در اپ): پنل ادمین ← رسانه‌های بیرونی ← تنظیمات کانال ایتا ←"
echo "توکن و ${BASHAR_EITAA_CHANNEL} ← «پیام آزمایشی» ← روشن‌کردن «ارسال خودکار» ← ذخیره"
echo "سپس verify.sh را اجرا کنید:  bash verify.sh"
