-- هجرة: دور «المالك» + أمين خدمة واحد لكل فرع. آمنة تتشغّل أكتر من مرة.
alter table servants alter column branch_id drop not null;

alter table servants drop constraint if exists servants_role_check;
alter table servants add constraint servants_role_check
  check (role in ('owner', 'servant', 'branch_admin', 'service_admin', 'priest'));

-- المالك مالوش فرع
alter table servants drop constraint if exists servants_owner_no_branch;
alter table servants add constraint servants_owner_no_branch
  check (role <> 'owner' or branch_id is null);

-- أمين واحد شغّال لكل (فرع + قسم) — القسم بيتضاف في 008،
-- فبنعمل الفهرس الصح حسب وجود العمود وقت التشغيل
do $$
begin
  if exists (select 1 from information_schema.columns
              where table_name = 'servants' and column_name = 'section') then
    execute 'create unique index if not exists servants_one_admin_per_section
               on servants (branch_id, coalesce(section, ''boys''))
               where role = ''branch_admin'' and is_active';
  else
    execute 'create unique index if not exists servants_one_admin_per_branch
               on servants (branch_id)
               where role = ''branch_admin'' and is_active';
  end if;
end $$;
