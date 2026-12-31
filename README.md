> **🔒 نسخهٔ پاک‌سازی‌شده — هیچ رمز و توکنی در این ریپو نیست**
>
> برای اجرا، این ۴ مورد را جداگانه از مالک بگیرید و جای‌گذاری کنید:
> 1. **رمز root سرور** 80.91.208.240 ← در `deploy.json` (کپی از `deploy.json.example`)
> 2. **توکن گیت‌هاب** با دسترسی `repo` ← در `deploy.env` به‌جای `<GITHUB_TOKEN>` (کپی از `deploy.env.example`)
> 3. **توکن ربات ایتا** ← در `deploy.env` به‌جای `<EITAA_BOT_TOKEN>`
> 4. **`.env.production` سرور وُدّا** ← با scp از سرور بگیرید (دستور در vodda-README.md)
>
> بعد از جای‌گذاری: `mv deploy.env.example deploy.env && mv deploy.json.example deploy.json`

# بستهٔ استقرار سرور 80.91.208.240 — همهٔ پروژه‌ها

این بسته **دو پروژه را پوشش می‌دهد** (روی یک سرور مشترک):

## بخش ۱ — bashar-news-agency (خبرگزاری بسیج رشت)
اپ خبرگزاری — `Mhabib70/bashar-news-agency` — مسیر سرور: `/www/wwwroot/vodda/bashar`
→ راهنمای کامل: همین فایل (بخش‌های بعدی)

## بخش ۲ — وُدّا (VoddaProject) + منافسه
بک‌اند Go + فرانت Next.js — `Vodda-ir/VoddaProject` — مسیر سرور: `/www/wwwroot/vodda`
→ راهنمای کامل و جداگانه: **`vodda-README.md`** (دیپلوی وُدّا از ماشین داکردار با `deploy.sh` ریپو)
→ راستی‌آزمایی وُدّا از هر جایی: `bash vodda-verify.sh`
نسخهٔ هدف وُدّا: کدهای main تا کامیت `440f6e0` (PR #21: PWA + idempotency پرداخت + جذب استاد + SEO)

## محتویات بسته

| فایل | کاربرد |
|---|---|
| `deploy.env` | همهٔ تنظیمات: مسیرها، پورت، نام تصاویر داکر، حجم دیتابیس، توکن ایتا، URL گیت |
| `deploy.json` | اعتبارنامهٔ SSH (فرمتِ مصرفی توسط `ssh-run.py` و اسکریپت‌های پایتونی ریپو) |
| `deploy.sh` | اسکریپت کامل استقرار — **روی خود سرور** اجرا شود |
| `verify.sh` | راستی‌آزمایی پس از استقرار — روی سرور |
| `eitaa-test.sh` | تست توکن ربات ایتا — از هر جایی |
| `ssh-run.py` | اجرای دستور روی سرور از کامپیوتر شما (نیاز به `pip install paramiko`) |
| `rollback.sh` | برگشت سریع به نسخهٔ قبلی در صورت خرابی |
| `vodda-README.md` | راهنمای کامل دیپلوی وُدّا/منافسه (از ماشین داکردار) |
| `vodda-verify.sh` | راستی‌آزمایی وُدّا/منافسه از هر جایی |

⚠️ **هشدار امنیتی:** `deploy.json` شامل رمز root سرور است و `deploy.env` شامل توکن ربات ایتا و توکن گیت. این بسته را فقط در محل امن نگه دارید و بعد از استقرار توکن ایتا را در صورت نیاز از eitaayar.ir بازتولید کنید.

---

# بخش ۱ — bashar-news-agency

## راه A — روی خود سرور (ساده‌ترین)

فایل زیپ را روی سرور باز کنید و:

```bash
cd bashar-deploy-package
bash deploy.sh      # استقرار کامل: بک‌آپ ← pull ← بیلد ← مهاجرت ← ری‌استارت ← چک سلامت
bash verify.sh      # راستی‌آزمایی
```

## راه B — از یک سرویس/کامپیوتر دیگر (دستورات ssh خام)

```bash
# ۱) آپلود بسته
scp bashar-deploy-package.zip root@80.91.208.240:/tmp/
# (با رمز داخل deploy.json؛ اگر sshpass دارید: sshpass -p "$(python3 -c 'import json;print(json.load(open("deploy.json"))["password"])')" scp ...)

# ۲) ورود و اجرا
ssh root@80.91.208.240
cd /tmp && unzip bashar-deploy-package.zip && cd bashar-deploy-package
bash deploy.sh && bash verify.sh
```

یا بدون ورود تعاملی، تک‌تک دستورات معادل `deploy.sh`:

```bash
# به‌روزرسانی کد
ssh root@80.91.208.240 "cd /www/wwwroot/vodda/bashar && git fetch origin && git checkout main && git pull origin main && git log --oneline -6"

# بک‌آپ تصویر فعلی
ssh root@80.91.208.240 "docker tag vodda-bashar:prod vodda-bashar:backup-pre-manual || true"

# بیلد (مهاجر + اجرا)
ssh root@80.91.208.240 "cd /www/wwwroot/vodda && docker build -q -t vodda-bashar:migrator bashar && docker build --target runner -q -t vodda-bashar:prod bashar"

# مهاجرت دیتابیس (فقط اضافه‌کردنی — دیتا دست نمی‌خورد)
ssh root@80.91.208.240 "docker run --rm -v bashar_bashar-db:/app/db -e DATABASE_URL=file:/app/db/custom.db vodda-bashar:migrator"

# بازسازی کانتینر
ssh root@80.91.208.240 "cd /www/wwwroot/vodda && docker compose -f docker-compose.deploy.yml up -d bashar"

# چک سلامت (باید 200 بدهد)
ssh root@80.91.208.240 "curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:3424/api/bootstrap"
```

یا با پایتون (نیاز: `pip install paramiko`):

```bash
python3 ssh-run.py "cd /www/wwwroot/vodda/bashar && git log --oneline -3"
python3 ssh-run.py "cd /www/wwwroot/vodda && docker compose -f docker-compose.deploy.yml up -d bashar" 300
```

## راه C — اگر پوشهٔ سرور clone گیت نبود

```bash
cd /www/wwwroot/vodda
mv bashar bashar.old-$(date +%m%d)
git clone "https://<GITHUB_TOKEN>@github.com/Mhabib70/bashar-news-agency.git" bashar --branch main
# سپس deploy.sh را اجرا کنید
```

---

## پس از استقرار — چک‌لیست دستورالعمل اصلی

1. **کانال ایتا:** ورود با ادمین کل ← پنل ادمین ← «رسانه‌های بیرونی» ← کارت «تنظیمات کانال ایتا» ←
   توکن و `@testkhabarapp` ← دکمهٔ «پیام آزمایشی» (توکن همین الان تست شده و کار می‌کند) ← کلید **«ارسال خودکار هنگام انتشار نهایی»** روشن ← ذخیره.
   (توکن/کانال همچنین به‌عنوان fallback توسط `deploy.sh` در env سرور ست می‌شوند — مقادیر موجود حذف نمی‌شوند.)
2. **تست نهایی:** ارسال خبر با ۲ عکس توسط خبرنگار ← چک‌لیست ظاهر شود ← انتشار نهایی ادمین با تیک «خبر فوری» ← نوار قرمز فید + اعلان ← پیام خودکار با رسانه‌ها روی `testkhabarapp` ← «کیف خبرنگار من» و «کارنامهٔ ماه» (PDF) ← ری‌استارت سرویس و بررسی ماندگاری دیتا.
3. **/api/app-version:** فیلد `webVersion` باید پر باشد (از `.next/BUILD_ID`). دیالوگ «اپ به‌روزرسانی شد» از `data/changelog.json` (نسخهٔ 2.9.4) می‌خواند.
4. **بک‌آپ/Sentry/Push:** فقط گزارش — `verify.sh` بخش ۵ و ۶.

## برگشت به عقب (rollback)

```bash
ssh root@80.91.208.240
docker tag vodda-bashar:backup-pre-<زمان> vodda-bashar:prod
cd /www/wwwroot/vodda && docker compose -f docker-compose.deploy.yml up -d bashar
```
(زمان دقیق تگ بک‌آپ با `docker images vodda-bashar` دیده می‌شود.)

## قواعد ثابت (همیشه)

- دیتابیس را پاک نکنید — مهاجرت‌ها فقط اضافه‌کردنی‌اند (backward compatible).
- env های موجود سرور (`SESSION_SECRET`, `SUPER_ADMIN_PHONE`, ...) را حذف یا بازنویسی نکنید.
- فقط پروژهٔ `bashar` دست بخورد — سایت‌های دیگر سرور (پورت‌های 80/8080/8090) دست‌نخورده‌اند.

---

# بخش ۳ — پاکسازی دیسک سرور (حذف رهیاب معنوی و واردات خودرو)

آزادسازی فضا با حذف کامل دو پروژهٔ قدیمی — بدون هیچ آسیبی به وُدّا، منافسه و bashar:

```bash
bash server-status.sh                   # گزارش کامل وضعیت سرور (فقط خواندنی)
bash cleanup-remove-projects.sh plan    # پیش‌نمایش: چه چیزی حذف می‌شود و چه اندازه دارد
bash cleanup-remove-projects.sh export  # بکاپ کد و دیتا در /root/export-backups
bash cleanup-remove-projects.sh delete  # حذف واقعی + نظافت داکر + گزارش فضای آزادشده
```

تضمین امنیتی: هر نامی که vodda / bashar / monafaseh دارد (پوشه، کانتینر، تصویر، حجم، سرویس) در همهٔ مراحل فیلتر و محافظت می‌شود.
راهنمای کامل گام‌به‌گام: **SERVER-CLEANUP.md**
