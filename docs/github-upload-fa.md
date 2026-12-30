# راهنمای GitHub برای مبتدی‌ها (بدون Terminal و بدون دستور Git)

این راهنما فقط برای قرار دادن فایل‌های پروژه در GitHub است. لازم نیست Git یا برنامه‌نویسی بلد باشی.

## پیش از شروع

1. فایل ZIP پروژه را روی کامپیوتر دانلود کن.
2. روی ZIP راست‌کلیک کن و **Extract All** را بزن.
3. پوشه‌ی استخراج‌شده را باز کن. باید فایل `README.md` و پوشه‌های `supabase`، `routeros`، `scripts`، `sql` و `docs` را ببینی.
4. هیچ مقدار محرمانه‌ای را وارد فایل‌ها نکن. فایل‌های این بسته فقط placeholder دارند.

## بخش اول: ساخت مخزن در GitHub

1. به [github.com](https://github.com) برو و وارد حساب خودت شو. اگر حساب نداری، ابتدا حساب بساز.
2. از صفحه‌ی اصلی روی علامت `+` بالا سمت راست کلیک کن و **New repository** را انتخاب کن؛ یا مستقیماً [صفحه ساخت مخزن](https://github.com/new) را باز کن.
3. در **Repository name** بنویس: `mikrotik-supabase-monitor`.
4. در Description بنویس: `MikroTik RouterOS to Supabase heartbeat monitoring`.
5. برای شروع **Private** را انتخاب کن. بعداً در صورت تصمیم به انتشار عمومی می‌توانی Visibility را تغییر بدهی.
6. گزینه‌های **Add a README file**، **Add .gitignore** و **Choose a license** را فعلاً انتخاب نکن؛ این بسته خودش README و فایل‌های لازم را دارد.
7. روی **Create repository** کلیک کن.

## بخش دوم: آپلود پوشه‌ها و فایل‌ها

1. در مخزن تازه‌ساخته‌شده، **Add file** و بعد **Upload files** را انتخاب کن.
2. در File Explorer ویندوز، وارد پوشه‌ی استخراج‌شده شو؛ یعنی همان جایی که `README.md` را می‌بینی.
3. محتویات داخل آن پوشه را انتخاب کن: `Ctrl + A`.
4. فایل‌ها و پوشه‌های انتخاب‌شده را با ماوس به کادر Upload در مرورگر بکش و رها کن. خود فایل ZIP را آپلود نکن؛ باید محتویات Extract شده را بفرستی.
5. قبل از ثبت، فهرست را بررسی کن. باید `README.md` در ریشه‌ی مخزن باشد، نه داخل یک پوشه‌ی اضافی. باید پوشه‌های `supabase`، `routeros`، `scripts`، `sql`، `docs` و `.github` هم دیده شوند.
6. اگر پوشه‌ها منتقل نشدند، هر پوشه را جداگانه با Drag & Drop در همان صفحه آپلود کن؛ یا از GitHub Desktop استفاده کن. GitHub از آپلود چند فایل و Drag & Drop فایل/پوشه از صفحه‌ی Upload پشتیبانی می‌کند. محدودیت آپلود مرورگر 100 فایل در هر نوبت و 25 MiB برای هر فایل است.
7. در قسمت **Commit changes** پیام زیر را بنویس: `Add initial MikroTik Supabase Monitor project`.
8. گزینه‌ی **Commit directly to the main branch** را انتخاب کن و روی **Commit changes** بزن.

## بخش سوم: مطمئن شو درست آپلود شده

صفحه‌ی اصلی مخزن باید چیزی شبیه این ساختار را نشان دهد:

```text
mikrotik-supabase-monitor/
├── README.md
├── README.en.md
├── SECURITY.md
├── CHANGELOG.md
├── supabase/
├── routeros/
├── scripts/
├── sql/
└── docs/
```

اگر README فارسی در صفحه‌ی اصلی نمایش داده شد و پوشه‌ها در ریشه بودند، آپلود درست انجام شده است.

## چند نکته‌ی مهم

- فایل ZIP را داخل مخزن آپلود نکن؛ فایل‌ها را از حالت فشرده خارج و بعد محتویات را آپلود کن.
- GitHub جای نگهداری کد است؛ این کار به‌تنهایی چیزی را روی MikroTik یا Supabase اجرا نمی‌کند.
- برای هر تغییر بعدی، فایل جدید را از همین مسیر **Add file → Upload files** اضافه/جایگزین و یک Commit جدا ثبت کن.
- تا وقتی با ساختار و امنیت پروژه آشنا نشده‌ای، مخزن را Private نگه دار.
- GitHub به طور معمول فایل‌های بزرگ‌تر از 25 MiB را از طریق مرورگر نمی‌پذیرد؛ این بسته بسیار کوچک‌تر از آن است.

## لینک‌های رسمی راهنما

- [ساخت یک مخزن جدید](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository)
- [آپلود فایل‌ها و پوشه‌ها به مخزن](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository)
