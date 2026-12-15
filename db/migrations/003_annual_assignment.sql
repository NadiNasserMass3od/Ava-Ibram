-- هجرة ٣: الإسناد السنوي، تعدد مسؤولي الفرع، وسجل أيام الحضور. آمنة تتشغّل أكتر من مرة.

-- ١) الفرع ممكن يكون ليه أكتر من مسؤول
drop index if exists servants_one_admin_per_branch;

-- ٢) الزيارة مابقتش لازم تكون مربوطة بإسناد حملة (الإسناد بقى سنوي على المكان)
alter table visits alter column assignment_id drop not null;

-- ٣) أيام الحضور
create table if not exists attendance_days (
  branch_id uuid not null references branches(id) on delete cascade,
  day date not null,
  created_by uuid references servants(id),
  created_at timestamptz not null default now(),
  primary key (branch_id, day)
);

-- ٤) ننقل الإسناد القديم (اللي كان على الحملات) للمسؤول الدائم عن المكان
insert into place_servants (place_id, servant_id, is_primary)
select distinct on (a.place_id) a.place_id, a.servant_id, true
  from assignments a
 where not exists (select 1 from place_servants ps where ps.place_id = a.place_id)
 order by a.place_id, a.is_primary desc, a.created_at asc
on conflict (place_id, servant_id) do nothing;

-- ٥) الأيام اللي فيها حضور متسجل تظهر في القائمة
-- من ٠٠٨ يوم الحضور بقى لكل قسم لوحده، فبنستخدم exists بدل on conflict
-- عشان الهجرة تشتغل سواء الجدول لسه (branch, day) أو بقى (branch, section, day)
insert into attendance_days (branch_id, day)
select distinct s.branch_id, a.day
  from attendance a
  join servants s on s.id = a.servant_id
 where s.branch_id is not null
   and not exists (
     select 1 from attendance_days d
      where d.branch_id = s.branch_id and d.day = a.day
   );
