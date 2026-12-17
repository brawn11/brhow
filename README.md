# BrhoTweak v3.0 & BRHO Analytics

حزمة متكاملة وجاهزة للرفع إلى GitHub تجمع بين:
1. **تويك الرسالة الترحيبية (`BrhoTweak.dylib`)** بدون أي قفل اشتراك إجباري، مع تسجيل الزيارات مباشرة في Supabase.
2. **لوحة تحليلات الزيارات للويب و iOS** عبر Supabase و GitHub Pages.

## التعديلات المنفّذة في هذا الإصدار (v3.0.0)
- عرض رسالة الترحيب فقط (`اهلا بك ( تم فتح جميع المزايا ) BRHO VIP`).
- عبارة الدعم: `عند الاستفسار او حدوث مشكلة`.
- زر القناة: `اشترك بالقناة لكل جديد` يفتح رابط `https://t.me/+9R6AdlJ26cNlZWFk` مباشرة (داخل تطبيق التليجرام أو المتصفح).
- زر `تخطي` يغلق الرسالة ويفتح التطبيق مباشرة بدون أي شاشة قفل.
- حذف شاشة الاشتراك الإجباري (`AuthViewV2`) ومدير الرموز (`UserAuthManager` و `codes.json`) بالكامل.
- إضافة وحدة `BrhoVisitTracker` لتسجيل الزيارة عند فتح التطبيق داخل جدول `page_views` في Supabase بالوسم `BrhoTweak (iOS)` لتظهر تلقائياً في فلتر iOS داخل `dashboard.html` مع منع التكرار لمدة 5 دقائق وتحديد الدولة والمدينة ونوع الجهاز والنظام.
- تحديث `setup.sql` بإضافة سياسة الحذف للمستخدم المسجّل لتعمل أزرار حذف الزيارات داخل `dashboard.html`.

## هيكل الحزمة
- `.github/workflows/build.yml`: بناء تلقائي لملف `BrhoTweak.dylib` (إصدار Release موقّع بـ `ldid`) عبر GitHub Actions.
- `BrhoTweak_Source/`: ملفات مشروع Theos الكاملة لبناء `BrhoTweak.dylib` (`Makefile`, `control`, `BrhoTweak.plist`, `Tweak.xm`, `BrhoBannerView.h/.m`, `BrhoVisitTracker.h/.m`).
- `config.js`: إعدادات الربط الموحدة مع Supabase.
- `tracker.js`: سكريبت تتبع زيارات صفحات الويب.
- `dashboard.html`: لوحة التحليلات المتقدمة (iOS + Web).
- `index.html`: الصفحة الرئيسية.
- `hh.html`: صفحة تتبع مباشرة مرتبطة بـ `config.js`.
- `setup.sql`: إنشاء جدول `page_views` وسياسات الأمان RLS في Supabase.

## طريقة الرفع وبناء ملف `BrhoTweak.dylib`
1. فك ضغط الملف وارفع جميع المحتويات (بما فيها مجلد `.github/workflows/build.yml` المخفي) إلى مستودعك في GitHub على فرع `main`.
2. يُفضّل الرفع باستخدام `git` (مثل تطبيق iSH) لضمان رفع المجلد المخفي `.github`.
3. بعد الرفع، افتح تبويب **Actions** في GitHub ستجد مسار **Build BrhoTweak (Welcome & Analytics)** يعمل تلقائياً (أو شغّله يدوياً عبر `Run workflow`).
4. بعد اكتمال البناء، حمّل ملف `BrhoTweak-v3-dylib` من قسم **Artifacts**؛ ستجد بداخله `BrhoTweak.dylib` الجاهز للحقن.

## تشغيل لوحة التحليلات (Supabase + GitHub Pages)
1. نفّذ محتوى `setup.sql` في **SQL Editor** داخل Supabase (يُضيف الجدول والفهرس وسياسات الإدخال والقراءة والحذف).
2. تأكد من إنشاء حساب دخول من **Authentication -> Users** في Supabase للدخول إلى `dashboard.html`.
3. فعّل **GitHub Pages** من إعدادات المستودع على فرع `main` والمجلد `/` (Root).

## ملاحظة تقنية مهمة
- تم تصميم التويك للحقن داخل ملفات **IPA** الفردية. إذا أردت تثبيته كحزمة جيلبريك عامة، غيّر قيمة `Bundles` داخل `BrhoTweak_Source/BrhoTweak.plist` إلى معرّف التطبيق المطلوب فقط حتى لا يظهر في جميع التطبيقات (مع العلم أنه يتجاهل `com.apple.springboard` والإضافات `.appex` تلقائياً).
- لفتح رابط القناة مباشرة داخل تطبيق التليجرام دون المرور بالمتصفح، يمكنك إضافة `tg` ضمن `LSApplicationQueriesSchemes` في `Info.plist` للتطبيق المضيف (وعند عدم وجوده يعمل الرابط `https://t.me/+9R6AdlJ26cNlZWFk` تلقائياً).
