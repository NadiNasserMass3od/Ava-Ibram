-- الفرع بيتقسم قسمين: أولاد (boys) وبنات (girls).
-- البيانات القديمة كلها بتتحول لقسم الأولاد من غير ما تضيع.
alter table servants add column if not exists section text;
alter table places add column if not exists section text;
alter table campaigns add column if not exists section text;
alter table attendance_days add column if not exists section text;

alter table servants drop constraint if exists servants_section_check;
alter table servants add constraint servants_section_check
  check (section is null or section in ('boys', 'girls'));
alter table places drop constraint if exists places_section_check;
alter table places add constraint places_section_check
  check (section is null or section in ('boys', 'girls'));
alter table campaigns drop constraint if exists campaigns_section_check;
alter table campaigns add constraint campaigns_section_check
  check (section is null or section in ('boys', 'girls'));
alter table attendance_days drop constraint if exists attendance_days_section_check;
alter table attendance_days add constraint attendance_days_section_check
  check (section is null or section in ('boys', 'girls'));

-- الترحيل: كل اللي موجود دلوقتي على قسم الأولاد
update servants set section = 'boys' where section is null and branch_id is not null;
update places set section = 'boys' where section is null;
update campaigns set section = 'boys' where section is null;
update attendance_days set section = 'boys' where section is null;

-- يوم الحضور بقى لكل قسم لوحده
alter table attendance_days alter column section set default 'boys';
alter table attendance_days alter column section set not null;
alter table attendance_days drop constraint if exists attendance_days_pkey;
alter table attendance_days add primary key (branch_id, section, day);

create index if not exists places_branch_section_idx on places (branch_id, section);
create index if not exists servants_branch_section_idx on servants (branch_id, section);
