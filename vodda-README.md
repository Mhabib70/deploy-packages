# راهنمای استقرار وُدّا (VoddaProject) — از یک سرویس/کامپیوتر دیگر

پروژه: `Vodda-ir/VoddaProject` (بک‌اند Go + فرانت Next.js + منافسه + bashar در یک compose)
سرور: `80.91.208.240` — مسیر: `/www/wwwroot/vodda` — همان سرور bashar

## معماری دیپلوی وُدّا (مهم!)

برخلاف bashar که روی خود سرور بیلد می‌شود، دیپلوی رسمی وُدّا **از روی یک ماشین با داکر** انجام می‌شود:
اسکریپت `deploy.sh` ریپو، تصاویر backend/frontend را **لوکال** می‌سازد، به‌صورت bundle آپلود می‌کند، و روی سرور استک کامل را بالا می‌آورد.

سرویس‌های استک (`docker-compose.deploy.yml`):
| سرویس | تصویر | پورت داخلی |
|---|---|---|
| mysql | mysql:8.0 | 127.0.0.1:3422→3306 |
| backend (Go) | vodda-backend:prod | 3420 |
| frontend (Next) | vodda-frontend:prod | 3421 |
| monafaseh | vodda-monafaseh:prod | — |
| bashar | vodda-bashar:prod | 3424 |
| transport | vodda-transport:prod | — |

## پیش‌نیازها (روی ماشین/سرویس دیپلوی)

1. **دوکر + docker compose** نصب باشد
2. **کلون ریپو** (کامیت‌های جدید ۴تایی روی main هستند):
   ```bash
   git clone https://<GITHUB_TOKEN>@github.com/Vodda-ir/VoddaProject.git vodda
   cd vodda
   git log --oneline -5   # باید 440f6e0 بالای لیست باشد (PR #21: PWA + idempotency پرداخت + رتبه‌بندی جستجو؛ شامل aa2ee6d رفع قیف استاد هم هست)
   ```
3. **deploy.json** این بسته را داخل ریشهٔ ریپو کپی کنید (فرمت دقیقاً همان چیزی است که deploy.sh می‌خواند: ip/username/path/password/domains)
4. **.env.production** — الزامی! deploy.sh بدون آن متوقف می‌شود. این فایل روی سرور است؛ یک‌بار بگیرید:
   ```bash
   # رمز SSH داخل deploy.json همین بسته است
   sshpass -p "$(python3 -c 'import json;print(json.load(open("deploy.json"))["password"])')" \
     scp root@80.91.208.240:/www/wwwroot/vodda/.env.production ./.env.production
   ```
   (اگر sshpass ندارید: `scp root@80.91.208.240:/www/wwwroot/vodda/.env.production .` و رمز را دستی بدهید)

## دیپلوی کامل وُدّا + منافسه + bashar

```bash
./deploy.sh deploy
```
این دستور: بیلد backend/frontend لوکال ← ساخت bundle ← آپلود با rsync قابل‌ادامه ← لود تصاویر روی سرور ← بیلد monafaseh و bashar از سورس روی سرور ← اجرای مهاجرت‌ها روی حجم‌های واقعی (monafaseh_monafaseh-db و bashar_bashar-db) ← `docker compose -f docker-compose.deploy.yml --env-file .env.production up -d --wait`

## فقط وُدّا (backend+frontend+monafaseh — بدون bashar)

```bash
./deploy.sh deploy_web_only
```

## فقط bashar (با اسکریپت رسمی ودا — جایگزین deploy.sh این بسته)

```bash
./deploy.sh bashar
```

## راستی‌آزمایی پس از دیپلوی وُدّا

```bash
bash vodda-verify.sh     # از همین بسته — از هر جایی قابل اجراست
```
چک‌های دستی:
```bash
# صفحهٔ جدید جذب استاد (کامیت 59ad769):
curl -s https://vodda.ir/teaching | grep -o 'تدریس در وُدّا' | head -1
# API عمومی اساتید (مسیر زندهٔ بک‌اند — نسخهٔ /api/v1):
curl -s "https://api.vodda.ir/api/v1/teachers?take=1" | head -c 200
# پارامتر-سازگاری (کامیت 0ad79b7) — هر دو باید 200 بدهند:
curl -s -o /dev/null -w '%{http_code}\n' "https://api.vodda.ir/api/v1/teachers?take=1&available=true"
# اپ + PWA (PR #21):
curl -sI https://app.vodda.ir/ | head -3
curl -s -o /dev/null -w 'manifest: %{http_code}\n' https://app.vodda.ir/manifest.webmanifest
curl -s -o /dev/null -w 'sw.js: %{http_code}\n' https://app.vodda.ir/sw.js
# سلامت بک‌اند (uptime نشان می‌دهد آخرین ری‌استارت کی بوده):
curl -s https://api.vodda.ir/health
```
تست قیف استاد در مرورگر: `vodda.ir/teaching` ← دکمهٔ «شروع ثبت‌نام استادی» ← ورود OTP ← **بازگشت خودکار به فرم ثبت‌نام** (رفع باگ aa2ee6d).

## rollback وُدّا

تصویرهای ودا تگ backup ندارند؛ rollback = بیلد مجدد از کامیت قبلی:
```bash
git checkout <sha-قبلی>        # مثلاً کامیتی که روی سرور بود
./deploy.sh deploy
git checkout main
```

## نکتهٔ شبکه (اگر از داخل ایران هستید)

پورت 22 در برخی شبکه‌های ایران بلاک است. deploy.sh این را با تونل SSH-over-WebSocket پشتیبانی می‌کند — اگر لازم شد در `deploy.json` این را اضافه کنید:
```json
"ssh_proxy": { "host": "...", "port": 443, "tls": true, "path": "/..." }
```
(از سرویس‌های ابری خارج ایران، پورت 22 معمولاً بدون مشکل است.)

## قواعد ثابت

- `.env.production` را بازنویسی/حذف نکنید — فقط scp بگیرید
- مهاجرت‌ها با `prisma db push` روی حجم‌های واقعی اجرا می‌شوند — دیتا حفظ می‌شود
- استک mysql و همهٔ سرویس‌ها با `restart: unless-stopped` هستند — با `docker compose ... up -d` سرویس‌های سالم دست نمی‌خورند
