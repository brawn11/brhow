# BrhoAnalyticsTweak (Theos Project)

مشروع تويك iOS متكامل ومتوافق مع الحقن داخل ملفات **IPA** (عبر ESign / Feather / Scarlet / Sideloadly / TrollStore) وكذلك مع أجهزة الجيلبريك (`.deb`).

## المميزات:
1. **تتبع دقيق للزيارات (`BrhoAnalyticsTracker`)**:
   - يسجل اسم التطبيق، الإصدار، موديل الآيفون، إصدار iOS، الدولة، المدينة، ومعرّف الزائر الفريد (`session_id`) ويرسلها إلى Supabase تلقائياً في الخلفية مع حماية من التكرار خلال 5 دقائق.
2. **نافذة ترحيبية احترافية (`BrhoBannerView`)**:
   - تظهر تلقائياً فوق واجهة التطبيق مع زر تواصل تليجرام `@brhop1` وزر **تخطي** للدخول المباشر للتطبيق.
3. **بناء تلقائي عبر GitHub Actions (`.github/workflows/build.yml`)**:
   - ينتج ملف `BrhoAnalyticsTweak.dylib` موقّعاً وجاهزاً للحقن المباشر، بالإضافة إلى حزمة `.deb`.

## طريقة البناء عبر GitHub:
1. ارفع محتويات مجلد `brhow-main` إلى المستودع في GitHub (بحيث يكون `Makefile` و `.github` في جذر المستودع).
2. انتقل إلى تبويب **Actions** وشغّل **Build BrhoAnalyticsTweak**.
3. بعد اكتمال البناء، حمّل **BrhoAnalyticsTweak-build** وستجد بداخله `BrhoAnalyticsTweak.dylib` جاهزاً للعمل.
