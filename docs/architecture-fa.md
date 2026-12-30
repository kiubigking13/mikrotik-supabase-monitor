# راهنمای نصب MikroTik → Supabase

## معماری

```text
MikroTik --HTTPS POST--> Supabase Edge Function --> PostgreSQL
    |                          ^                    |
    |-- heartbeat ------------|                    |-- pg_cron: offline detection
    |-- boot -----------------|                    |
    |-- config_poll ----------|                    |
    |-- config_applied ------>|                    |
```

همه‌ی ارتباط‌ها از سمت MikroTik به بیرون آغاز می‌شوند؛ بنابراین CGNAT مانع دریافت لاگ نیست.

## 1) Supabase

1. یک پروژه‌ی جدید ایجاد کن.
2. فایل `supabase/migrations/20261230_000001_initial_monitor.sql` را کامل در SQL Editor اجرا کن.
3. خروجی Query پایانی باید یک ردیف با `device_name = mikrotik-main` نشان دهد.
4. اگر نام دستگاه دیگری می‌خواهی، پیش از اجرا عبارت `mikrotik-main` را در Migration و سپس در `routeros/install.rsc` با یک نام یکسان جایگزین کن.

## 2) توکن دستگاه

در Windows PowerShell اجرا کن:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\generate-token.ps1
```

یک توکن hexadecimal با 64 نویسه تولید می‌شود. آن را کپی کن؛ در GitHub، چت یا تصویر قرار نده.

در Supabase → Edge Functions → Secrets یک Secret بساز:

- Name: `MIKROTIK_DEVICE_TOKEN`
- Value: توکن 64 کاراکتری تولیدشده

## 3) Edge Function

1. Supabase → Edge Functions → Deploy a new function → Via Editor را باز کن.
2. نام تابع دقیقاً `mikrotik-monitor` باشد.
3. کد `supabase/functions/mikrotik-monitor/index.ts` را در Editor قرار بده.
4. در تنظیمات تابع، Verify JWT را خاموش کن. تابع خودش `x-device-token` را بررسی می‌کند. اگر این کنترل را حذف کنی، endpoint دیگر امن نیست.
5. Deploy کن.
6. از Project Settings → API این دو مقدار را بردار: Project URL و Publishable Key.

`service_role` یا Secret Key اصلی را هرگز در MikroTik یا مرورگر قرار نده. تابع از `SUPABASE_SECRET_KEYS` سمت سرور استفاده می‌کند.

## 4) آماده‌سازی RouterOS

فایل `routeros/install.rsc` را در یک ویرایشگر متن باز کن و همه‌ی موارد زیر را جایگزین کن:

| متن جایگزین | مقدار لازم |
|---|---|
| `PROJECT_REF` | شناسه پروژه، فقط قسمت بین `https://` و `.supabase.co` |
| `sb_publishable_REPLACE_WITH_KEY` | Publishable Key پروژه |
| `REPLACE_WITH_64_CHAR_HEX_TOKEN` | همان توکن ثبت‌شده در Supabase Secret |
| `mikrotik-main` | نام دقیق همان ردیف `routers.device_name` |

مثال: اگر URL این است `https://abc123.supabase.co`، مقدار `PROJECT_REF` باید `abc123` شود.

پیش از Import بررسی کن هیچ placeholder باقی نمانده باشد. مقدار واقعی توکن را در مخزن GitHub Commit نکن.

## 5) Backup و Import

1. از روتر Export و Backup بگیر.
2. فایل نهایی را در Winbox → Files آپلود کن.
3. اگر نسخه RouterOS گزینه‌ی `dry-run` را پشتیبانی می‌کند، اول اجرا کن:

```routeros
/import file-name=install.rsc verbose=yes dry-run=yes
```

4. اگر Dry Run بدون خطا بود، Import واقعی را اجرا کن:

```routeros
/import file-name=install.rsc verbose=yes
```

این فایل فقط Script و Schedulerهای دارای پیشوند `sbmon-` خودش را ایجاد/جایگزین می‌کند؛ تنظیمات WAN، NAT، Firewall، DHCP، Bridge و Wi-Fi را تغییر نمی‌دهد.

## 6) تست

در Terminal روتر اجرا کن:

```routeros
/system script run sbmon-test
/system script run sbmon-config-poll
/system script run sbmon-heartbeat
```

سپس:

```routeros
/log print where message~"SBMON"
/system scheduler print detail where name~"sbmon-"
```

در Supabase SQL Editor، محتوای `sql/verify.sql` را اجرا کن. مقدار `is_online` باید true و `last_seen_at` باید تازه باشد.

## 7) فاصله Heartbeat

در جدول `public.routers`، فیلد `heartbeat_interval_seconds` یکی از مقادیر 60، 120، 300، 600، 900 یا 1800 را می‌پذیرد. MikroTik هر دقیقه تنظیم را می‌خواند، Scheduler را عوض می‌کند و مقدار اعمال‌شده را در `applied_heartbeat_interval_seconds` تأیید می‌کند.

Offline پس از سه برابر فاصله‌ی اعمال‌شده تشخیص داده می‌شود. Cron هر یک دقیقه اجرا می‌شود؛ زمان ثبت Offline، زمان تشخیص سیستم است و نه لزوماً لحظه‌ی فیزیکی قطع.

## 8) حذف نصب

در صورت نیاز، فایل `routeros/uninstall.rsc` را Import کن. این فایل فقط Scriptها و Schedulerهای با نام `sbmon-*` را پاک می‌کند؛ هیچ سطری از دیتابیس Supabase را حذف نمی‌کند.

## محدودیت نسخه

این بسته برای یک MikroTik در هر Supabase Project و RouterOS 7.13+ تهیه شده است. حالت One-Time Check در این نسخه پیاده‌سازی نشده. RouterOS 6 پشتیبانی نمی‌شود.
