# MikroTik → Supabase Monitor

بسته‌ی قابل‌استفاده‌ی مجدد برای ثبت روشن‌شدن، Heartbeat، قطع ارتباط و اتصال مجدد MikroTik در Supabase.

> **وضعیت نسخه:** 1.0.0 · **حالت فعلی:** فقط Heartbeat · **RouterOS هدف:** 7.13 یا جدیدتر

[راهنمای تصویری و مرحله‌به‌مرحله‌ی انتشار در GitHub](docs/github-upload-fa.md) · [معماری](docs/architecture-fa.md) · [امنیت](SECURITY.md) · [تغییرات](CHANGELOG.md)

## این مخزن چه کاری می‌کند؟

- روتر با درخواست خروجی HTTPS به Supabase متصل می‌شود؛ برای CGNAT به Port Forwarding یا IP عمومی نیاز ندارد.
- رویداد `boot` هنگام روشن‌شدن روتر ثبت می‌شود.
- روتر در فاصله‌ی تنظیم‌شده Heartbeat می‌فرستد.
- Supabase با Cron، قطع‌شدن Heartbeat را تشخیص می‌دهد و `offline` ثبت می‌کند.
- اولین Heartbeat پس از قطعی، `reconnected` ثبت می‌کند.
- فاصله Heartbeat از فیلد دیتابیس قابل تغییر است؛ روتر تنظیم را با polling می‌گیرد و اعمال آن را تأیید می‌کند.

**این نسخه فقط حالت Heartbeat را پیاده‌سازی می‌کند.** حالت One-Time Check در این مخزن فعال نیست و نباید در پنل یا دیتابیس روی آن حساب کرد.

## ساختار مخزن

```text
.
├── README.md
├── SECURITY.md
├── CHANGELOG.md
├── supabase/
│   ├── config.toml
│   ├── migrations/20261230_000001_initial_monitor.sql
│   └── functions/mikrotik-monitor/index.ts
├── routeros/
│   ├── install.rsc
│   └── uninstall.rsc
├── scripts/generate-token.ps1
├── sql/
│   ├── register-admin.sql
│   └── verify.sql
└── docs/
    ├── architecture-fa.md
    └── github-upload-fa.md
```

## پیش‌نیازها

- یک پروژه‌ی Supabase تازه یا پروژه‌ای که ساختار هم‌نام و متعارض نداشته باشد.
- یک MikroTik با RouterOS **7.13 یا جدیدتر**.
- دسترسی خروجی HTTPS و DNS از روتر.
- ساعت صحیح روتر و امکان بررسی گواهی HTTPS.
- برای نصب اولیه، دسترسی مدیر به Supabase و Winbox/Terminal.

در RouterOS 7.13، دستورهای `:onerror` و `:deserialize` اضافه شدند؛ نصب‌کننده به این قابلیت‌ها نیاز دارد. [یادداشت انتشار RouterOS 7.13](https://mikrotik.wiki/wiki/MikroTik_RouterOS_7.13.x) · [راهنمای رسمی Scripting](https://manual.mikrotik.com/docs/developer-guides/scripting/).

## راه‌اندازی سریع

جزئیات دقیق هر مرحله در [راهنمای نصب فارسی](docs/architecture-fa.md) آمده است. خلاصه:

1. فایل SQL داخل `supabase/migrations/` را در Supabase → SQL Editor اجرا کن.
2. با `scripts/generate-token.ps1` یک توکن تصادفی 64 کاراکتری بساز.
3. توکن را در Supabase → Edge Functions → Secrets با نام `MIKROTIK_DEVICE_TOKEN` ثبت کن.
4. تابع `mikrotik-monitor` را بساز، کد `supabase/functions/mikrotik-monitor/index.ts` را قرار بده و Deploy کن.
5. در تنظیمات تابع، Verify JWT را خاموش کن؛ خود تابع هدر `x-device-token` را بررسی می‌کند.
6. فایل `routeros/install.rsc` را کپی کن و فقط placeholderهای توضیح‌داده‌شده را جایگزین کن.
7. قبل از Import روی روتر، از تنظیمات Backup بگیر و ابتدا Dry Run را در نسخه‌ای که پشتیبانی می‌کند اجرا کن.
8. اسکریپت‌های تست را اجرا و نتیجه را با `sql/verify.sql` بررسی کن.

## پیکربندی RouterOS

در `routeros/install.rsc` این موارد باید با مقادیر پروژه‌ی خودت جایگزین شوند:

| Placeholder | مقدار |
|---|---|
| `PROJECT_REF` | بخش شناسه‌ی پروژه از URL، بدون `https://` و `.supabase.co` |
| `sb_publishable_REPLACE_WITH_KEY` | کلید Publishable همان پروژه |
| `REPLACE_WITH_64_CHAR_HEX_TOKEN` | توکن تولیدشده که در Supabase Secret ذخیره شده |
| `mikrotik-main` | نام دستگاه در جدول `public.routers`؛ در تمام فایل‌ها دقیقاً یکسان باشد |

توکن باید hexadecimal و 64 کاراکتری باشد؛ اسکریپت PowerShell همین قالب را تولید می‌کند. در فایل مخزن یا Issueهای GitHub مقدار واقعی نگذار.

## زمان‌بندی و تشخیص Offline

- مقدار پیش‌فرض Heartbeat برابر 60 ثانیه است.
- مقادیر مجاز: 60، 120، 300، 600، 900 و 1800 ثانیه.
- روتر تنظیمات را هر یک دقیقه poll می‌کند.
- پس از دریافت تنظیم جدید، Scheduler محلی را به‌روزرسانی و مقدار اعمال‌شده را به Supabase اعلام می‌کند.
- Offline پس از سه برابر فاصله‌ی اعمال‌شده تشخیص داده می‌شود؛ Cron هر یک دقیقه بررسی می‌کند.
- زمان `offline` زمان تشخیص توسط Cron است، نه الزاماً لحظه‌ی فیزیکی قطع. جزئیات رویداد آخرین Heartbeat موفق را نگه می‌دارند.

## امنیت

- **هرگز** `service_role`، `sb_secret_...`، رمز دیتابیس، توکن واقعی دستگاه یا فایل Backup را به GitHub نفرست.
- کلید Publishable برای قرارگرفتن در کد کلاینت/درخواست عمومی طراحی شده، ولی توکن دستگاه محرمانه است.
- توکن دستگاه داخل Script ذخیره می‌شود؛ دسترسی مدیریتی Winbox/SSH و مجوز خواندن Scriptها را محدود کن.
- این نسخه برای **یک روتر در هر پروژه Supabase** طراحی شده است. برای چند روتر، این نسخه را بدون طراحی احراز هویت چنددستگاهی گسترش نده.
- `routeros/uninstall.rsc` فقط اسکریپت‌ها و Schedulerهای دارای پیشوند `sbmon-` را حذف می‌کند؛ داده‌های Supabase را حذف نمی‌کند.
- جزئیات بیشتر در [SECURITY.md](SECURITY.md) است.

## GitHub فقط محل نگهداری سورس است

آپلود این مخزن به GitHub به‌تنهایی دیتابیس یا Edge Function را Deploy نمی‌کند و سایت مانیتورینگ را میزبانی نمی‌کند. استقرار همچنان در Supabase انجام می‌شود. در این نسخه GitHub Actions یا Deploy خودکار فعال نشده است.

## License

در این نسخه مجوزی تعیین نشده است. اگر مخزن را Public می‌کنی و می‌خواهی دیگران اجازه‌ی استفاده، تغییر و بازنشر داشته باشند، پیش از انتشار یک مجوز مناسب اضافه کن. برای شروع، مخزن را Private نگه دار تا اطلاعات و ساختار را بازبینی کنی.
