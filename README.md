# Backhaul Easy Installer

نصب و مدیریت ساده Backhaul برای ایجاد Reverse TCP Tunnel بین یک یا چند VPS ایران و یک VPS خارج، با انتقال پورت SSH و اجرای دائمی از طریق systemd.

## امکانات

- نصب Backhaul نسخه ثابت `v0.7.2` روی Ubuntu 22.04 (AMD64 / x86_64).
- نصب سرور ایران و ساخت خودکار توکن تصادفی ۶۴ کاراکتری.
- نمایش توکن در زمان ساخت برای کپی و نگهداری امن.
- دریافت IP و توکن سرور ایران در زمان نصب Client روی سرور خارج؛ ورود توکن بدون نمایش کاراکترها.
- پشتیبانی از چند سرور ایران روی یک سرور خارج با پروفایل‌های مستقل.
- اجرای خودکار سرویس پس از ریبوت و تلاش مجدد برای اتصال پس از قطعی.
- حفظ فایل‌های کانفیگ و سرویس‌های موجود؛ بدون تغییر خودکار تنظیمات SSH یا حساب‌های کاربری.
- گزینه مستقل نصب پنل مدیریت کاربران Rocket SSH روی سرور خارج با دانلود از مخزن `arazhost/rocket-ssh` و تأیید کاربر.
- بررسی اشغال بودن پورت‌های ایران در نصب کانفیگ جدید و امکان باز کردن پورت‌ها در UFW فعال با تأیید کاربر.

## معماری

```text
SSH Users                     IRAN VPS 1
IP-IRAN-1:2023  ----------->  Backhaul Server :3080 <-------+
                                                             |
SSH Users                     IRAN VPS 2                     |   Foreign VPS
IP-IRAN-2:2023  ----------->  Backhaul Server :3080 <-------+-- Backhaul Clients
                                                             |   Local SSH :2023
SSH Users                     IRAN VPS 3                     |
IP-IRAN-3:2023  ----------->  Backhaul Server :3080 <-------+
```

اتصال اولیه Backhaul از سرور خارج به سرور ایران برقرار می‌شود؛ ترافیک SSH کاربران از طریق سرور ایران به SSH سرور خارج منتقل می‌شود. در کانفیگ سرور ایران نیازی به ثبت IP سرور خارج نیست.

| پارامتر | مقدار پیش‌فرض |
| --- | --- |
| سیستم‌عامل | Ubuntu 22.04 |
| معماری | AMD64 / x86_64 |
| نسخه Backhaul | v0.7.2 |
| پروتکل | TCP |
| پورت ارتباط Backhaul روی ایران | 3080/TCP |
| پورت اتصال کاربران روی ایران | 2023/TCP |
| پورت SSH مقصد روی خارج | 2023/TCP |
| مسیر نصب | `/opt/backhaul/` |

## پیش‌نیازها

- دسترسی root یا sudo و سیستم دارای systemd.
- دسترسی به GitHub برای دانلود اسکریپت و فایل اجرایی.
- وجود ابزارهای `wget`، `openssl`، `tar` و `ss`.
- آزاد بودن پورت‌های 3080 و 2023 روی سرور ایران هنگام نصب جدید.
- فعال بودن SSH سرور خارج روی پورت 2023 و تعریف حساب‌های کاربران در آن (برای نصب پنل Rocket SSH، گزینه `4` در دسترس است).
- ابزار `curl` برای نصب اختیاری Rocket SSH و دسترسی به مخزن آن از سرور خارج.
- امکان برقراری ارتباط TCP از سرور خارج به پورت 3080 سرور ایران و دسترسی کاربران به پورت 2023 ایران.

در صورت نبود ابزارهای لازم:

```bash
sudo apt update
sudo apt install -y wget curl openssl tar iproute2 ca-certificates
```

## نصب و اجرا (روی هر دو سرور)

```bash
wget -O backhaul-install.sh https://raw.githubusercontent.com/arazhost/backhaul-installer/main/backhaul-install.sh && sudo bash backhaul-install.sh
```

قبل از اجرای اسکریپت دانلودشده با دسترسی root، توصیه می‌شود محتوای آن را بررسی کنید. برای دانلود و بررسی جداگانه:

```bash
wget -O backhaul-install.sh https://raw.githubusercontent.com/arazhost/backhaul-installer/main/backhaul-install.sh
less backhaul-install.sh
sudo bash backhaul-install.sh
```

منوی نصب:

```text
Backhaul v0.7.2
1) Install Iran server
2) Add Iran profile on foreign VPS
3) Show status
4) Install Rocket SSH panel (foreign VPS only)
0) Exit
```

| گزینه | کاربرد |
| --- | --- |
| 1 | نصب و راه‌اندازی Backhaul Server روی ایران |
| 2 | اضافه کردن پروفایل Backhaul Client روی خارج |
| 3 | نمایش نسخه، وضعیت سرویس‌ها و پورت‌های مرتبط |
| 4 | نصب اختیاری پنل مدیریت کاربران Rocket SSH فقط روی سرور خارج |
| 0 | خروج از اسکریپت |

## مرحله ۱: نصب سرور ایران

1. دستور نصب را روی VPS ایران اجرا کنید.
2. گزینه `1` را انتخاب کنید.
3. در نصب جدید، اسکریپت توکن را تولید و نمایش می‌دهد:

```text
New token (copy privately to the matching foreign client):
<64-character random hexadecimal token>
```

4. IP سرور ایران و توکن آن را در محلی امن (مانند Password Manager) ذخیره کنید.
5. اگر UFW فعال باشد، برای باز کردن پورت‌های 3080 و 2023 سؤال می‌شود. در صورت مناسب بودن دسترسی عمومی، `y` وارد کنید؛ در غیر این صورت قوانین محدود به IPهای مجاز را جداگانه تنظیم کنید. اسکریپت UFW غیرفعال را فعال نمی‌کند.

کانفیگ: `/opt/backhaul/config.toml`  
سرویس: `backhaul.service`

برای نصب جدید، تنظیمات کانفیگ به شکل زیر است (توکن واقعی به صورت خودکار جایگزین می‌شود):

```toml
[server]
bind_addr = "0.0.0.0:3080"
transport = "tcp"
token = "YOUR_SECRET_TOKEN"
nodelay = true
keepalive_period = 75
heartbeat = 40
sniffer = false
web_port = 0
log_level = "info"
skip_optz = true
ports = ["2023=2023"]
```

اگر کانفیگ از قبل وجود داشته باشد، اسکریپت آن را بازنویسی نمی‌کند و توکن جدید نمی‌سازد. برای مشاهده توکن موجود، فقط در ترمینال خصوصی خودتان اجرا کنید:

```bash
sudo grep '^token' /opt/backhaul/config.toml
```

بررسی وضعیت:

```bash
sudo systemctl status backhaul --no-pager -l
sudo ss -lntp | grep -E ':(2023|3080)\b'
```

پورت 3080 باید در اختیار Backhaul باشد. پورت 2023 ممکن است تا زمان اتصال Client خارج در حالت LISTEN قرار نگیرد.

## مرحله ۲: نصب سرور خارج

### نصب پنل Rocket SSH (اختیاری، قبل از Backhaul Client)

روی سرور خارج جدید اسکریپت نصب را اجرا کنید و گزینه `4` را انتخاب کنید. اگر پنل از قبل نصب است، از این مرحله عبور کنید. پس از تأیید با `y`، نصب‌کننده Rocket SSH از آدرس زیر با IPv4 دانلود و با Bash اجرا می‌شود:

```text
https://raw.githubusercontent.com/arazhost/rocket-ssh/refs/heads/main/install.sh
```

دستور مستقل معرفی‌شده برای نصب پنل:

```bash
bash <(curl -Ls https://raw.githubusercontent.com/arazhost/rocket-ssh/refs/heads/main/install.sh --ipv4)
```

گزینه `4` به‌جای اجرای مستقیم خروجی curl، فایل را موقتاً دانلود می‌کند، موفقیت دانلود و صحت نحوی Bash را بررسی می‌کند و فقط سپس آن را اجرا می‌کند. این بررسی جایگزین بازبینی امنیتی محتوای نصب‌کننده نیست. این گزینه به نصب Backhaul وابسته نیست و اسکریپت Backhaul مستقیماً کاربران SSH یا تنظیمات پنل را مدیریت نمی‌کند.

نصب‌کننده پنل با دسترسی root اجرا می‌شود و ممکن است تنظیمات SSH یا فایروال را تغییر دهد. قبل از نصب، منبع را بررسی کنید و دسترسی کنسول ارائه‌دهنده و نسخه پشتیبان داشته باشید. اگر دانلود با 404 یا خطای دسترسی مواجه شد، آدرس، شاخه `main` و سطح دسترسی مخزن را بررسی کنید. هیچ فایل دانلودشده ناموفق اجرا نمی‌شود.

پس از نصب پنل، پورت SSH را روی 2023 بررسی کنید و حساب‌های کاربران را از طریق پنل آماده کنید. نصب و انتقال خودکار حساب‌ها یا داده‌های پنل توسط Backhaul Installer انجام نمی‌شود.

### نصب Backhaul Client

ابتدا مطمئن شوید SSH سرور خارج روی پورت 2023 فعال است:

```bash
sudo ss -lntp | grep ':2023'
```

اسکریپت نصب را روی VPS خارج اجرا کرده و گزینه `2` را انتخاب کنید. سه مقدار زیر درخواست می‌شود:

```text
Profile name [iran1]: iran1
Iran VPS IPv4 address: IP-IRAN
Matching Iran token (64 hex characters):
```

- به جای `IP-IRAN` آدرس IPv4 واقعی سرور ایران را وارد کنید.
- همان توکن ۶۴ کاراکتری سرور ایران را وارد کنید (کاراکترها هنگام تایپ یا Paste نمایش داده نمی‌شوند).
- نام پروفایل دلخواه و یکتا است؛ با Enter مقدار پیش‌فرض `iran1` انتخاب می‌شود.

کانفیگ: `/opt/backhaul/iran1.toml`  
سرویس: `backhaul@iran1.service`

نمونه کانفیگ Client:

```toml
[client]
remote_addr = "IP-IRAN:3080"
transport = "tcp"
token = "YOUR_SECRET_TOKEN"
connection_pool = 8
aggressive_pool = false
keepalive_period = 75
dial_timeout = 10
retry_interval = 3
nodelay = true
sniffer = false
web_port = 0
log_level = "info"
skip_optz = true
```

بررسی وضعیت و لاگ روی خارج:

```bash
sudo systemctl status backhaul@iran1 --no-pager -l
sudo journalctl -u backhaul@iran1 -n 20 --no-pager
```

فعال بودن systemd به تنهایی به معنای برقراری تانل نیست؛ لاگ‌ها و اتصال واقعی کاربران را نیز بررسی کنید.

## مرحله ۳: اتصال کاربران

کاربران با اطلاعات زیر به سرور ایران متصل می‌شوند:

| فیلد | مقدار |
| --- | --- |
| Host | IP سرور ایران |
| Port | 2023 |
| Username | نام کاربری SSH سرور خارج |
| Password | رمز عبور SSH سرور خارج |

تست با SSH:

```bash
ssh -p 2023 user@IP-IRAN
```

حساب‌های کاربران در سرور خارج تعریف می‌شوند، نه روی سرورهای ایران. در صورت استفاده از احراز هویت با رمز عبور، SSH سرور خارج باید مطابق سیاست امنیتی شما آن را برای کاربران مجاز پشتیبانی کند. ترجیحاً از کلید SSH استفاده کنید.

## اضافه کردن سرورهای ایران بیشتر

روی هر VPS ایران جدید، گزینه `1` را اجرا و توکن اختصاصی آن را ذخیره کنید. سپس در VPS خارج مجدداً اسکریپت را اجرا و گزینه `2` را انتخاب کنید. نام پروفایل جدید (مثلاً `iran2`)، IP و توکن همان VPS ایران را وارد کنید.

| سرور ایران | کانفیگ روی خارج | سرویس روی خارج |
| --- | --- | --- |
| Iran 1 | `iran1.toml` | `backhaul@iran1.service` |
| Iran 2 | `iran2.toml` | `backhaul@iran2.service` |
| Iran 3 | `iran3.toml` | `backhaul@iran3.service` |

همه کانفیگ‌ها در `/opt/backhaul/` قرار می‌گیرند و از یک فایل سرویس قالب `/etc/systemd/system/backhaul@.service` استفاده می‌کنند. هر سرور ایران می‌تواند پورت‌های یکسان داشته باشد، چون VPS و IP مستقلی دارد. برای هر ایران یک توکن مستقل نگهداری کنید.

## تعویض سرور خارج

اگر VPS خارج نیاز به جایگزینی داشت، کانفیگ‌های ایران در این معماری به IP خارج وابسته نیستند. روی VPS جدید، در صورت نیاز با گزینه `4` پنل Rocket SSH را نصب کنید، SSH مقصد را روی پورت 2023 و حساب‌های کاربران را به صورت امن آماده کنید؛ سپس با گزینه `2` برای هر سرور ایران یک پروفایل با IP و توکن موجود بسازید. در صورت دسترسی، سرویس متناظر روی خارج قدیمی را قبل از جابه‌جایی متوقف کنید تا دو Client هم‌زمان برای یک پروفایل فعالیت نکنند.

در صورت داشتن نسخه پشتیبان امن از کانفیگ‌ها، می‌توانید آن‌ها را بازیابی کرده و اسکریپت را برای هر پروفایل موجود اجرا کنید؛ اسکریپت فایل موجود را حفظ می‌کند و سرویس آن را فعال می‌کند.

اتصال‌های قبلی SSH با تعویض سرور ممکن است قطع شوند. همچنین کلید میزبان SSH سرور جدید ممکن است متفاوت باشد؛ قبل از پذیرش کلید جدید، اثر انگشت آن را از یک مسیر مطمئن بررسی کنید. اسکریپت Failover خودکار یا انتقال حساب‌های SSH انجام نمی‌دهد.

## دستورات مدیریت

### روی ایران

```bash
sudo systemctl status backhaul --no-pager -l
sudo systemctl restart backhaul
sudo systemctl stop backhaul
sudo systemctl start backhaul
sudo journalctl -u backhaul -n 30 --no-pager
sudo journalctl -u backhaul -f
```

### روی خارج (پروفایل iran1)

```bash
sudo systemctl status backhaul@iran1 --no-pager -l
sudo systemctl restart backhaul@iran1
sudo systemctl stop backhaul@iran1
sudo systemctl start backhaul@iran1
sudo journalctl -u backhaul@iran1 -n 30 --no-pager
sudo journalctl -u backhaul@iran1 -f
```

مشاهده همه سرویس‌ها و نسخه نصب‌شده روی هر دو سرور:

```bash
sudo systemctl list-units --all 'backhaul*.service' --no-pager
/opt/backhaul/backhaul -v
```

برای اعمال تغییر دستی کانفیگ، سرویس متناظر را restart کنید. انتخاب مجدد گزینه نصب، کانفیگ موجود را تغییر نمی‌دهد و لزوماً سرویس فعال را restart نمی‌کند.

## عیب‌یابی

| خطا یا وضعیت | بررسی لازم |
| --- | --- |
| `invalid security token received` | مطابقت توکن دو سمت و عدم وجود فاصله یا اشتباه هنگام کپی؛ در صورت افشای توکن آن را عوض کنید. |
| `failed to receive control channel response ... EOF` | لاگ سرور ایران را نیز بررسی کنید؛ توکن نادرست یکی از علت‌های ممکن است. |
| `connection refused` / `timeout` | وضعیت سرویس ایران، IP مقصد و دسترسی مجاز به TCP 3080 را بررسی کنید. |
| `address already in use` | بررسی اشغال بودن پورت روی ایران؛ SSH مدیریتی فعال را بدون مسیر دسترسی جایگزین تغییر ندهید. |
| سرویس خارج `backhaul.service` دنبال `config.toml` می‌گردد | در معماری فوق سرویس خارج `backhaul@iran1.service` است. اگر سرویس ساده اشتباهاً روی خارج ایجاد شده و استفاده دیگری ندارد، آن را غیرفعال کنید. |
| سرویس active است ولی کاربران متصل نمی‌شوند | لاگ هر دو سمت، پورت 2023 ایران، SSH مقصد روی خارج، حساب کاربر و فایروال را بررسی کنید. |
| نسخه موجود متفاوت است | اسکریپت فایل اجرایی نسخه متفاوت را خودکار جایگزین نمی‌کند؛ مهاجرت نسخه را جداگانه بررسی کنید. |

اگر سرویس ساده به اشتباه روی **خارج** ایجاد شده است و هیچ کاربرد دیگری ندارد:

```bash
sudo systemctl disable --now backhaul.service
```

این دستور را روی سرور ایران اجرا نکنید.

## امنیت و پشتیبان‌گیری

- فقط اسکریپت نصب و README را در Repository عمومی قرار دهید؛ فایل‌های TOML واقعی، توکن‌ها، رمز کاربران و کلیدهای خصوصی SSH را منتشر نکنید.
- فایل‌های کانفیگ شامل اطلاعات حساس هستند. در نصب جدید با مجوز `600` ذخیره می‌شوند؛ نسخه‌های پشتیبان را رمزگذاری و دسترسی آن‌ها را محدود کنید.
- از `/opt/backhaul/iran*.toml` (یا سایر نام‌های پروفایل خود)، `/opt/backhaul/config.toml` روی ایران و فایل‌های systemd مرتبط نسخه پشتیبان امن نگه دارید.
- توکن اشتباه ممکن است در لاگ Backhaul نمایش داده شود. قبل از اشتراک‌گذاری لاگ، توکن‌ها و سایر اطلاعات حساس را حذف کنید؛ اگر توکن افشا شد، آن را در هر دو سمت تعویض کنید.
- دسترسی به پورت‌های Backhaul و SSH را تا حد امکان به منابع مجاز محدود کنید. اگر UFW یا فایروال ارائه‌دهنده را تغییر می‌دهید، مراقب قطع دسترسی SSH مدیریتی باشید.
- توکن Backhaul جایگزین احراز هویت SSH نیست. TCP ساده نیز به خودی خود TLS فراهم نمی‌کند؛ SSH احراز هویت و رمزنگاری نشست خودش را انجام می‌دهد.

## محدودیت‌ها

این اسکریپت برای Ubuntu 22.04 با معماری AMD64 و Backhaul v0.7.2 طراحی شده است. گزینه `4` فقط نصب‌کننده مستقل Rocket SSH را اجرا می‌کند و به در دسترس بودن مخزن آن وابسته است. تنظیم مستقیم SSH، مدیریت یا انتقال حساب کاربران و داده‌های پنل، تهیه نسخه پشتیبان خودکار، تغییر کانفیگ موجود و Failover خودکار خارج از امکانات فعلی اسکریپت هستند. دسترسی شبکه و منابع VPS نیز بر تعداد پروفایل‌ها و کیفیت اتصال اثر می‌گذارند.

## منابع

- مخزن نصب: [arazhost/backhaul-installer](https://github.com/arazhost/backhaul-installer)
- پنل مدیریت کاربران: [arazhost/rocket-ssh](https://github.com/arazhost/rocket-ssh)
- پروژه اصلی: [Musixal/Backhaul](https://github.com/Musixal/Backhaul)
- نسخه مورد استفاده: [Backhaul v0.7.2](https://github.com/Musixal/Backhaul/releases/tag/v0.7.2)
