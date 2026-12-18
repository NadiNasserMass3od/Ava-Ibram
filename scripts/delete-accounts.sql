-- حذف نهائي لكل الحسابات ما عدا حساب المالك (nadi).
-- اللي بيتمسح مع الحساب (cascade): الزيارات، الإسنادات، مسؤوليات الأماكن (place_servants)، الحضور.
-- اللي بيفضل: الفروع، الأماكن، المخدومين، الافتقادات — بس المراجع اللي بتشاور على حساب اتمسح بتتفضّى (null).
-- بيتشغّل بـ: psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f scripts/delete-accounts.sql
-- خد نسخة احتياطية قبل ما تشغّله.

begin;

create temporary table doomed on commit drop as
  select id from servants
   where role <> 'owner'
     and lower(username) <> 'nadi';

-- ١) فك المراجع اللي مش on delete cascade (من غيرها الحذف بيرفض)
update places
   set details_updated_by = null
 where details_updated_by in (select id from doomed);

update place_location_changes
   set changed_by = null
 where changed_by in (select id from doomed);

update campaigns
   set opened_by = null
 where opened_by in (select id from doomed);

update campaigns
   set closed_by = null
 where closed_by in (select id from doomed);

update assignments
   set assigned_by = null
 where assigned_by in (select id from doomed);

update attendance_days
   set created_by = null
 where created_by in (select id from doomed);

update attendance
   set recorded_by = null
 where recorded_by in (select id from doomed);

-- ٢) الحذف نفسه: الزيارات والإسنادات ومسؤوليات الأماكن والحضور بيمسحوا مع الحساب
delete from servants where id in (select id from doomed);

commit;
