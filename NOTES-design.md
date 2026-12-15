# حالة شغل التصميم (١٥ ديسمبر ٤:٠٥ ص)

## متبعت للوالد
٣ اتجاهات تصميم (dir1 هادئ وكنسي / dir2 حديث M3 / dir3 غني وأنيق)، كل اتجاه ٣ شاشات + غامق للرئيسية.
الصور في /downloads/dir{1,2,3}-{login,admin,places}.png و dir{1,2,3}-admin-dark.png.
مستني اختيار نادي لاتجاه.

## في الريبو (مرفوع)
- 1002b87: «مسؤول كل مكان» بدل «الإسناد» في النصوص الظاهرة.
- 4817df7: أقسام الأمين في شرايط بتلتف (بدل تبويبات بتتقص).

## محلي بس (مش مرفوع) — تصميم من الأول
- lib/theme.dart: توكنز كاملة (AppPalette/AppFontSize/AppSpace/AppRadius/AppIconSize/AppText + ثيمات فاتح وغامق).
- lib/ui.dart: LoadingView, ErrorView, EmptyView, AppCard, SectionTitle, StatTile, StatusTag + ألوان من الثيم (dangerColor/warnColor/okColor/softBrand).
- خط IBM Plex Sans Arabic في assets/fonts (٤ أوزان) + fontFamily في الثيم.
- سكربت refactor بدّل الألوان الثابتة ومقاسات النص والمسافات في كل الشاشات (flutter analyze نضيف).
- lib/design/preview_main.dart: شاشات المعاينة للاتجاهات الثلاثة (--dart-define=DIRECTION=1|2|3).

## فاضل
1. اختيار الاتجاه من نادي.
2. إعادة بناء الشاشات على الاتجاه الفائز + مكوّنات مشتركة كاملة (زر أساسي/ثانوي، حقل، تبويب، شريط علوي، بادج، صف قائمة).
3. إصلاح عدم تحميل assets/icon.png في نسخة الويب (الشعار مش بيظهر في الدخول).
4. صور كل شاشة فاتح وغامق، وبعدها بناء APK.

## أوامر
flutter: PATH=/tmp/fl/flutter/bin PUB_CACHE=/tmp/pubcache
dev server: cd worker && node scripts/dev-server.mjs (PGlite، 8787)
حسابات: admin/Admin@2026 · mina/Mina@2026 · peter/Peter@2026 (مفيش owner في السيد المحلي)
