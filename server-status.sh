#!/usr/bin/env bash
# ============================================================
# server-status.sh — گزارش کامل وضعیت سرور 80.91.208.240
# فقط خواندنی: هیچ چیزی را تغییر نمی‌دهد.
# اجرا روی خود سرور:   bash server-status.sh
# ============================================================
set +e
LINE="──────────────────────────────────────────────────────"

echo "════════ گزارش وضعیت سرور — $(date '+%Y-%m-%d %H:%M:%S') ════════"

echo; echo "$LINE"; echo "۱) سیستم"
echo "hostname : $(hostname)"
uptime
grep PRETTY_NAME /etc/os-release 2>/dev/null | cut -d'"' -f2
echo "kernel   : $(uname -r)"

echo; echo "$LINE"; echo "۲) دیسک (df — پارتیشن‌های اصلی)"
df -h 2>/dev/null | grep -Ev 'tmpfs|udev|loop|overlay ' || df -h

echo; echo "بزرگ‌ترین پوشه‌ها (du — ممکن است کمی طول بکشد):"
timeout 300 du -sh /www/wwwroot/* 2>/dev/null | sort -rh | head -15
timeout 300 du -sh /root/* /opt/* /var/www/* /srv/* /home/* 2>/dev/null | sort -rh | head -15
timeout 300 du -sh /var/lib/docker /var/log /tmp 2>/dev/null

echo; echo "$LINE"; echo "۳) حافظه و پردازنده"
free -h
echo "CPU cores: $(nproc)   load: $(cat /proc/loadavg 2>/dev/null)"
ps aux --sort=-%mem 2>/dev/null | awk 'NR<=8{printf "  %-8s %5s%% %5s%%  %s\n", $1, $3, $4, $11}'

echo; echo "$LINE"; echo "۴) پورت‌های در حال گوش‌دادن"
ss -tlnp 2>/dev/null | sed -E 's/users:\(\("[^"]+",[0-9]+,[0-9]+\)\)//'

echo; echo "$LINE"; echo "۵) داکر — کانتینرها"
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null
echo; echo "تصاویر:"
docker images --format 'table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}' 2>/dev/null
echo; echo "حجم‌ها (volumes):"
docker volume ls 2>/dev/null
echo; echo "مصرف کلی داکر:"
docker system df 2>/dev/null

echo; echo "$LINE"; echo "۶) pm2"
if command -v pm2 >/dev/null 2>&1; then pm2 list 2>/dev/null; else echo "pm2 نصب نیست"; fi

echo; echo "$LINE"; echo "۷) سرویس‌های systemd در حال اجرا (غیر سیستمی)"
systemctl list-units --type=service --state=running --no-pager --no-legend 2>/dev/null \
  | grep -Ev 'systemd|dbus|ssh\.service|cron|network|getty|polkit|rsyslog|login|udev|resolved|timesync|journal|unattended|user@|multipathd' \
  | awk '{printf "  %s\n", $1}'

echo; echo "$LINE"; echo "۸) پوشهٔ /www/wwwroot و پروژه‌های آن"
ls -la /www/wwwroot 2>/dev/null
for d in /www/wwwroot/*/; do
  [ -d "$d" ] || continue
  echo "  ── $d"
  ls "$d" 2>/dev/null | head -12 | sed 's/^/      /'
done

echo; echo "$LINE"; echo "۹) کرن‌جاب‌های root"
crontab -l 2>/dev/null || echo "  (crontab خالی است)"

echo; echo "$LINE"; echo "۱۰) nginx (اگر نصب باشد)"
nginx -v 2>&1 | head -1
ls /etc/nginx/sites-enabled /etc/nginx/conf.d 2>/dev/null | sed 's/^/  /'

echo
echo "════════ پایان گزارش — برای پاکسازی: bash cleanup-remove-projects.sh plan ════════"
