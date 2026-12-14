-- مسح كل البيانات (بما فيها البيانات الوهمية) مع الحفاظ على الجداول نفسها.
-- استخدمه قبل إدخال بيانات حقيقية:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f db/reset-data.sql
-- بعد المسح، أول نشر (أو تشغيل worker/scripts/ensure-owner.mjs) هيعمل حساب المالك تاني.
begin;
truncate table visit_people, visits, assignments, campaigns, people, place_servants,
               places, attendance, servants, branches cascade;
commit;
