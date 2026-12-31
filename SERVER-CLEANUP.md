# راهنمای پاکسازی دیسک سرور — حذف «رهیاب معنوی» و «واردات خودرو»

سرور: `80.91.208.240` — این اسکریپت‌ها **روی خود سرور** اجرا می‌شوند.

## هدف

آزادسازی فضای دیسک با حذف کامل دو پروژهٔ قدیمی:

| پروژه | پورت | وضعیت |
|---|---|---|
| رهیاب معنوی (rahyab-ma-navi) | 8090 | حذف می‌شود |
| واردات خودرو (car-import) | 8080 | حذف می‌شود |
| **وُدّا + منافسه** | 3420/3421/3422 | **محفوظ — دست نمی‌خورد** |
| **bashar (خبرگزاری)** | 3424/80 | **محفوظ — دست نمی‌خورد** |

## تضمین امنیتی

اسکریپت در همهٔ مراحل، هر نامی که `vodda` یا `bashar` یا `monafaseh` در آن باشد را فیلتر می‌کند
(پوشه، کانتینر، تصویر، حجم داکر، سرویس systemd، پروسهٔ pm2). یعنی دیتابیس خبرگزاری
(`bashar_bashar-db`) و همهٔ سرویس‌های وُدّا از هر جهت محافظت‌اند.

## ترتیب اجرا (روی سرور)

```bash
cd bashar-deploy-package   # یا هر جایی که این دو اسکریپت هستند

# ۱) وضعیت کامل فعلی سرور (فقط خواندنی — گزارش کامل دیسک/داکر/سرویس‌ها)
bash server-status.sh > /root/status-BEFORE.txt

# ۲) پیش‌نمایش حذف: چه چیزی پیدا می‌شود؟ چه اندازه‌ای دارد؟ هیچ چیزی تغییر نمی‌کند
bash cleanup-remove-projects.sh plan

# ۳) خروجی/بکاپ گرفتن از کد و دیتای دو پروژه در /root/export-backups
bash cleanup-remove-projects.sh export

# (اختیاری اما توصیه‌شده) بردن بکاپ‌ها به کامپیوتر خودتان — از جای دیگری:
scp 'root@80.91.208.240:/root/export-backups/*.tar.gz' ./

# ۴) حذف واقعی: توقف سرویس + حذف پوشه/کانتینر/تصویر/حجم + نظافت داکر
bash cleanup-remove-projects.sh delete

# ۵) وضعیت پس از پاکسازی و مقایسه با قبل
bash server-status.sh > /root/status-AFTER.txt
diff /root/status-BEFORE.txt /root/status-AFTER.txt
```

اگر اسکریپت پوشه‌ها را خودش پیدا نکرد، مسیرها را دستی بدهید:

```bash
TARGET_DIRS="/www/wwwroot/rahyab /www/wwwroot/car-import" bash cleanup-remove-projects.sh plan
TARGET_DIRS="/www/wwwroot/rahyab /www/wwwroot/car-import" bash cleanup-remove-projects.sh export
TARGET_DIRS="/www/wwwroot/rahyab /www/wwwroot/car-import" bash cleanup-remove-projects.sh delete
```

## چه چیزی حذف می‌شود؟

1. کانتینرهای داکری که روی پورت 8080 یا 8090 منتشر شده‌اند یا نامشان با الگوی رهیاب/واردات می‌خواند
2. پوشهٔ پروژه‌ها (کد + فایل‌های env + دیتابیس‌های داخل پوشه)
3. تصاویر داکر با نام هم‌الگو
4. حجم‌های (volume) داکر هم‌الگو — قبلش بکاپ گرفته می‌شود
5. پروسه‌های pm2 و سرویس‌های systemd هم‌الگو
6. کش بیلد داکر، کش apt و لاگ‌های قدیمی ژورنال (نظافت عمومی — فقط بلااستفاده‌ها)

## محافظِ حذف-بدون-بکاپ

اسکریپت `delete` اگر هیچ فایل بکاپی در `/root/export-backups` نباشد، متوقف می‌شود.
اگر واقعاً بکاپ نمی‌خواهید: `FORCE_DELETE=1 bash cleanup-remove-projects.sh delete`

## اجرا توسط هوش مصنوعی دیگر / اسکریپت اتوماتیک

توالی دستورات با پایتون (paramiko) از بیرون سرور:

```bash
pip install paramiko
python3 ssh-run.py "bash /tmp/pkg/server-status.sh" 300
python3 ssh-run.py "bash /tmp/pkg/cleanup-remove-projects.sh plan" 120
python3 ssh-run.py "bash /tmp/pkg/cleanup-remove-projects.sh export" 600
python3 ssh-run.py "bash /tmp/pkg/cleanup-remove-projects.sh delete" 600
```

(بسته را اول با scp به `/tmp/pkg` روی سرور منتقل کنید — توضیح کامل در README.md اصلی بسته.)
