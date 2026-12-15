# حالة الشغل (للمتابعة بعد الـcompaction)

## خلص ومتدفع على main
- 6156838 تواريخ معزولة + مصطلحات + صف أمين الفرع + السجل + كارت المالك + تعديل بياناتي + أيام التذكير
- b9fccd5 تيستات المسؤولين
- 9cb9512 حضور صفحة كاملة (حفظ واحد/حذف يوم/تقرير + رسالة جروب) + أيقونة اللانشر
- 19a885c تواريخ LTR صريح في العناوين + ألوان حاضر/غايب/اعتذر + «حفظ» من غير عدد
- a9c246a دالة التاريخ الوحيدة lib/utils/date_format.dart بصيغة yyyy/MM/dd

## شغال دلوقتي (لسه متدفعش)
- worker: GET/PATCH/DELETE /api/people/:id (personDetail/personUpdate/personDelete + repo.personWithPlace/personVisits/updatePerson/deactivatePerson)
  الصلاحية: اللي إيده على المكان (placeForServant / placeForAdmin)، الحذف soft (is_active=false)
  متجرب لايف: detail 200، patch 200، study_year غلط 400 (اتشال)، delete 200، بعده 404، خادم تاني 404
- npm test 16/16

## شغال دلوقتي (لسه متدفعش) — UI تفاصيل المخدوم
- app/lib/screens/person_detail_screen.dart: تفاصيل + تعديل (dialog) + حذف بتأكيد، تحليل نضيف
- place_screen: الضغط على صف المخدوم يفتحه وبيعمل reload لو رجع بتغيير
- api.dart: اتضاف patch()
- لسه متأكدش بصريًا: الضغط على صف المخدوم مش بيتسجل في درايفر المتصفح (نفس مشكلة «السجل») — محتاج تجربة من الموبايل أو تحقق تاني

## خلص (متدفعش لسه) — حقول المخدوم الجديدة
- db/migrations/005_people_fields.sql + schema.sql: people.country, people.father_of_confession, people.birth_date, servants.birth_date
- repo: personWithPlace/updatePerson/listPeople بيرجعوا الحقول، personUpdate في index.js بيقبلها (birth_date لازم yyyy-mm-dd وإلا 400)
- متجرب لايف على dev-server: patch بالحقول الجديدة 200، تاريخ غلط 400، detail بيرجعهم

## اللي بعده
1. UI: إضافة البلد/أب الاعتراف/تاريخ الميلاد في فورم المخدوم (person_detail_screen) + توسيع المسافات في الفورم
   وفورم إضافة مخدوم في place_screen: دوس على صف المخدوم → شاشة تفاصيل (اسم/تليفون/كلية/سنة/بلد/قرابة/المكان + آخر الزيارات) + زرار تعديل (فورم) + حذف بتأكيد → api.patch/delete
2. البلد + أب الاعتراف: DB (people.country, people.father_of_confession) + API + الشاشات + توسيع المسافات في الفورم
3. الأعياد: birth_date للمخدومين والخدام + شاشة «الأعياد» (نهارده) + إعدادات إشعار
4. APK واحد بعد البنود دي

## أوامر
- flutter: PATH=/tmp/fl/flutter/bin PUB_CACHE=/tmp/pubcache
- dev server: cd worker && setsid nohup node scripts/dev-server.mjs > /tmp/dev.log 2>&1 &
- web serve: cd app/build/web && setsid nohup python3 -m http.server 8165 &
- سكرين شوت: node /tmp/v2.mjs <port> <url> <prefix> '<json steps>' (الإحداثيات CSS px = صورة/2)
