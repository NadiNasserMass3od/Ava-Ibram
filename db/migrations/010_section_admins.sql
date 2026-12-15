-- كل قسم ليه أمينه: بنشيل قيد «أمين واحد للفرع» ونستبدله بـ(فرع + قسم)
drop index if exists servants_one_admin_per_branch;
drop index if exists servants_one_admin_per_section;

create unique index if not exists servants_one_admin_per_section
  on servants (branch_id, coalesce(section, 'boys'))
  where role = 'branch_admin' and is_active;
