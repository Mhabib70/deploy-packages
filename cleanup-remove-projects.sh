#!/usr/bin/env bash
# ============================================================
# cleanup-remove-projects.sh — حذف کامل «رهیاب معنوی» و «واردات خودرو» از سرور
# هدف: آزادسازی فضای دیسک (مدیریت دیسک سرور 80.91.208.240)
#
# تضمین امنیتی: وُدّا، منافسه و bashar هرگز دست نمی‌خورند —
#   پوشه‌ها/کانتینرها/تصاویر/حجم‌هایی که نامشان vodda/bashar/monafaseh دارد
#   در همهٔ مراحل فیلتر و دور ریخته می‌شوند.
#
# حالت‌ها (فقط یکی):
#   plan    (پیش‌فرض) فقط شناسایی و گزارش — هیچ چیزی تغییر نمی‌کند
#   export            خروجی/بکاپ گرفتن از کد و دیتا در /root/export-backups
#   delete            حذف واقعی: توقف سرویس + حذف پوشه/کانتینر/تصویر/حجم
#   status            گزارش سریع دیسک (df + پورت‌ها)
#
# مثال:
#   bash cleanup-remove-projects.sh plan
#   bash cleanup-remove-projects.sh export
#   bash cleanup-remove-projects.sh delete
#   TARGET_DIRS="/www/wwwroot/rahyab /www/wwwroot/car-import" bash cleanup-remove-projects.sh delete
# ============================================================
set -uo pipefail

MODE="${1:-plan}"
TS="$(date +%Y%m%d-%H%M)"
BACKUP_ROOT="/root/export-backups"
LINE="──────────────────────────────────────────────────────"

# نام‌هایی که هرگز نباید حذف شوند (محافظت ودا/bashar/منافسه)
PROTECT_RE='vodda|bashar|monafaseh'
# الگوهای نام پروژه‌های هدف (رهیاب معنوی / واردات خودرو)
TARGET_RE='rahya?ab|rahyabi|ma-navi|maavi|معنوی|رهاییاب|رهیاب|car[_-]?import|carimport|import[_-]?car|khodro|khoodro|خودرو|واردات'

echo "═══ مدیریت دیسک سرور — حالت: ${MODE} — $(date '+%F %T') ═══"

# ───────────────────────── کشف خودکار اهداف ─────────────────────────
find_dirs() {
  # اگر کاربر دستی داده، همان را استفاده کن؛ وگرنه جست‌وجو در ریشه‌های معمول
  if [ -n "${TARGET_DIRS:-}" ]; then
    echo "$TARGET_DIRS"
  else
    find /www/wwwroot /root /opt /var/www /srv /home -maxdepth 2 -type d 2>/dev/null \
      | grep -Ei "$TARGET_RE" \
      | grep -Ev "$PROTECT_RE" \
      | grep -v node_modules || true
  fi
}

# فیلتر ایمنی نهایی: هر مسیر باید به الگوی هدف بخورد و به الگوی محافظت نخورد
safe_dirs() {
  local d out=""
  for d in $1; do
    case "$d" in
      */node_modules/*|*/.git/*) continue ;;
    esac
    if echo "$d" | grep -Eiq "$TARGET_RE" && ! echo "$d" | grep -Eiq "$PROTECT_RE"; then
      out="$out$d\n"
    else
      echo "⚠ رد شد (خارج از الگوی هدف یا محافظت‌شده): $d" >&2
    fi
  done
  echo -e "$out" | sed '/^$/d'
}

disk_report() {
  echo; echo "$LINE"; echo "دیسک (df /):"
  df -h / 2>/dev/null
  echo; echo "پورت‌های 8080/8090:"
  ss -tlnp 2>/dev/null | grep -E ':8080 |:8090 ' || echo "  هر دو پورت آزادند ✔"
}

# ───────────────────────── حالت status ─────────────────────────
if [ "$MODE" = "status" ]; then
  if [ -f "$(dirname "$0")/server-status.sh" ]; then
    bash "$(dirname "$0")/server-status.sh"
  else
    disk_report
  fi
  exit 0
fi

# ───────────────────────── کشف و پیش‌نمایش ─────────────────────────
echo; echo "$LINE"; echo "۱) پورت‌های 8080 و 8090 (پروسهٔ در حال اجرا)"
for P in 8080 8090; do
  L="$(ss -tlnp 2>/dev/null | grep ":${P} " || true)"
  if [ -n "$L" ]; then
    echo "  پورت ${P}: فعال ← ${L}" | sed -E 's/users:\(\(//; s/\)\)//'
    PID="$(echo "$L" | grep -oE 'pid=[0-9]+' | head -1 | cut -d= -f2)"
    if [ -n "$PID" ]; then
      echo "    فرآیند: $(cat /proc/$PID/comm 2>/dev/null) — cwd: $(readlink /proc/$PID/cwd 2>/dev/null)"
    fi
  else
    echo "  پورت ${P}: آزاد (هیچ سرویسی روی آن نیست)"
  fi
done

echo; echo "$LINE"; echo "۲) کانتینرهای داکر مرتبط (پورت 8080/8090 یا نام هدف)"
docker ps -a --format '  {{.Names}} | تصویر: {{.Image}} | پورت‌ها: {{.Ports}}' 2>/dev/null \
  | grep -Ei ':8080->|:8090->' | grep -Ev "$PROTECT_RE" || echo "  (هیچ)"

echo; echo "$LINE"; echo "۳) پوشه‌های کاندید حذف + حجم هرکدام"
DIRS="$(safe_dirs "$(find_dirs)")"
if [ -z "$DIRS" ]; then
  echo "  هیچ پوشه‌ای به‌صورت خودکار پیدا نشد."
  echo "  اگر مسیر را می‌دانید، دستی بدهید:"
  echo '    TARGET_DIRS="/مسیر/رهیاب /مسیر/واردات" bash cleanup-remove-projects.sh <mode>'
else
  SIZE_SUM=""
  for d in $DIRS; do
    S="$(timeout 120 du -sh "$d" 2>/dev/null | awk '{print $1}')"
    echo "  ${d}   (${S:-?})"
  done
fi

echo; echo "$LINE"; echo "۴) حجم‌های داکر مرتبط"
VOLS="$(docker volume ls -q 2>/dev/null | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || true)"
if [ -n "$VOLS" ]; then
  for v in $VOLS; do
    S="$(timeout 60 du -sh "/var/lib/docker/volumes/${v}/_data" 2>/dev/null | awk '{print $1}')"
    echo "  ${v}   (${S:-?})"
  done
else
  echo "  (هیچ)"
fi

echo; echo "$LINE"; echo "۵) تصاویر داکر مرتبط"
docker images --format '  {{.Repository}}:{{.Tag}}  ({{.Size}})' 2>/dev/null \
  | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || echo "  (هیچ)"

echo; echo "$LINE"; echo "۶) pm2 و systemd"
if command -v pm2 >/dev/null 2>&1; then
  pm2 jlist 2>/dev/null | python3 -c "
import sys, json
try:
    for a in json.load(sys.stdin): print('  pm2:', a['name'])
except Exception: pass" | grep -Ei "$(echo "$TARGET_RE" | sed 's/|/\\|/g')" 2>/dev/null || true
fi
systemctl list-units --all --type=service --no-legend 2>/dev/null \
  | awk '{print $1}' | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" | sed 's/^/  systemd: /' || true

echo; disk_report

# ───────────────────────── حالت export ─────────────────────────
if [ "$MODE" = "export" ]; then
  if [ -z "$DIRS" ]; then echo; echo "✖ پوشه‌ای برای بکاپ پیدا نشد (TARGET_DIRS را دستی بدهید)"; exit 1; fi
  mkdir -p "$BACKUP_ROOT"
  echo; echo "═══ بکاپ گرفتن در ${BACKUP_ROOT} ═══"
  for d in $DIRS; do
    NAME="$(basename "$d")"
    OUT="${BACKUP_ROOT}/${NAME}-code-${TS}.tar.gz"
    echo "→ بکاپ کد و دیتا: $d"
    tar czf "$OUT" --exclude=node_modules --exclude=.next --exclude=dist --exclude=.cache \
      -C "$(dirname "$d")" "$(basename "$d")" 2>/dev/null \
      && ls -lh "$OUT" | awk '{print "   ✔", $9, "—", $5}'
  done
  for v in $VOLS; do
    SRC="/var/lib/docker/volumes/${v}/_data"
    if [ -d "$SRC" ]; then
      OUT="${BACKUP_ROOT}/${v}-data-${TS}.tar.gz"
      echo "→ بکاپ حجم داکر: $v"
      tar czf "$OUT" -C "$SRC" . 2>/dev/null && ls -lh "$OUT" | awk '{print "   ✔", $9, "—", $5}'
    fi
  done
  echo
  echo "همهٔ بکاپ‌ها: $(ls -lh "$BACKUP_ROOT" 2>/dev/null | tail -n +2 | wc -l) فایل در ${BACKUP_ROOT}"
  echo "برای بردن بکاپ‌ها به کامپیوتر خودتان (از جای دیگری اجرا کنید):"
  echo "  scp 'root@80.91.208.240:${BACKUP_ROOT}/*.tar.gz' ./"
  echo
  echo "بعد از اطمینان از بکاپ، حذف را اجرا کنید:  bash cleanup-remove-projects.sh delete"
  exit 0
fi

# ───────────────────────── حالت delete ─────────────────────────
if [ "$MODE" = "delete" ]; then
  if [ -z "$DIRS" ] && [ -z "$VOLS" ]; then
    echo; echo "هیچ هدفی برای حذف پیدا نشد — کاری انجام نشد."; exit 0
  fi
  # محافظ: بدون بکاپ حذف نکن (مگر FORCE_DELETE=1)
  if [ "${FORCE_DELETE:-0}" != "1" ] && ! ls "${BACKUP_ROOT}"/*.tar.gz >/dev/null 2>&1; then
    echo; echo "✖ هیچ بکاپی در ${BACKUP_ROOT} نیست!"
    echo "  اول اجرا کنید:  bash cleanup-remove-projects.sh export"
    echo "  اگر مطمئنید بکاپ لازم نیست:  FORCE_DELETE=1 bash cleanup-remove-projects.sh delete"
    exit 1
  fi
  echo; echo "═══ حذف واقعی شروع شد ═══"

  echo; echo "— ۱) توقف و حذف کانتینرها (فقط هدف)"
  for C in $(docker ps -a --format '{{.Names}}|{{.Ports}}' 2>/dev/null \
      | grep -Ei ':8080->|:8090->' | cut -d'|' -f1 | grep -Ev "$PROTECT_RE" || true); do
    echo "  → docker rm -f ${C}"; docker rm -f "$C" >/dev/null 2>&1 || true
  done
  for C in $(docker ps -a --format '{{.Names}}' 2>/dev/null | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || true); do
    echo "  → docker rm -f ${C}"; docker rm -f "$C" >/dev/null 2>&1 || true
  done

  echo; echo "— ۲) compose down در پوشه‌های هدف (اگر compose دارند)"
  for d in $DIRS; do
    [ -d "$d" ] || continue
    for CF in "$d"/docker-compose*.yml "$d"/docker-compose*.yaml "$d"/compose*.yml "$d"/compose*.yaml; do
      if [ -f "$CF" ]; then
        echo "  → docker compose down (${CF})"
        ( cd "$d" && docker compose -f "$(basename "$CF")" down --remove-orphans >/dev/null 2>&1 ) || true
      fi
    done
  done

  echo; echo "— ۳) pm2"
  if command -v pm2 >/dev/null 2>&1; then
    for P in $(pm2 jlist 2>/dev/null | python3 -c "
import sys, json
try:
    for a in json.load(sys.stdin): print(a['name'])
except Exception: pass" | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || true); do
      echo "  → pm2 delete ${P}"; pm2 delete "$P" >/dev/null 2>&1 || true
    done
    pm2 save >/dev/null 2>&1 || true
  else
    echo "  (pm2 نصب نیست)"
  fi

  echo; echo "— ۴) سرویس‌های systemd"
  for U in $(systemctl list-units --all --type=service --no-legend 2>/dev/null \
      | awk '{print $1}' | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || true); do
    echo "  → systemctl disable --now ${U}"; systemctl disable --now "$U" >/dev/null 2>&1 || true
  done

  echo; echo "— ۵) حذف تصاویر داکر هدف"
  for I in $(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null \
      | grep -Ei "$TARGET_RE" | grep -Ev "$PROTECT_RE" || true); do
    echo "  → docker rmi ${I}"; docker rmi -f "$I" >/dev/null 2>&1 || true
  done

  echo; echo "— ۶) حذف حجم‌های داکر هدف"
  for v in $VOLS; do
    echo "  → docker volume rm ${v}"; docker volume rm -f "$v" >/dev/null 2>&1 || true
  done

  echo; echo "— ۷) حذف پوشه‌های پروژه"
  for d in $DIRS; do
    if [ -d "$d" ]; then
      echo "  → rm -rf ${d}"; rm -rf "$d"
    else
      echo "  (از قبل نیست: ${d})"
    fi
  done

  echo; echo "— ۸) نظافت داکر و کش (فقط بلااستفاده‌ها — کانتینرهای در حال اجرا دست نمی‌خورند)"
  docker system prune -f >/dev/null 2>&1 && echo "  ✔ system prune"
  docker builder prune -f >/dev/null 2>&1 && echo "  ✔ builder prune (کش بیلد)"
  apt-get clean >/dev/null 2>&1 && echo "  ✔ apt clean"
  journalctl --vacuum-time=7d >/dev/null 2>&1 && echo "  ✔ لاگ ژورنال به ۷ روز آخر محدود شد"

  echo; echo "═══ حذف کامل شد — وضعیت نهایی ═══"
  disk_report
  echo
  echo "پورت‌های 80/3424 و همهٔ سرویس‌های وُدّا و bashar باید همچنان بالا باشند:"
  docker ps --format '  {{.Names}} | {{.Status}} | {{.Ports}}' 2>/dev/null
  exit 0
fi

# حالت plan (پیش‌فرض) تا اینجا فقط گزارش داده — پایان
echo
echo "═══ حالت plan: هیچ چیزی تغییر نکرد ═══"
echo "مرحلهٔ بعد:  bash cleanup-remove-projects.sh export   ← بکاپ"
echo "سپس:        bash cleanup-remove-projects.sh delete   ← حذف واقعی"
