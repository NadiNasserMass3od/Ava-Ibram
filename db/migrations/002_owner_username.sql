-- هجرة: يوزر حساب المالك يبقى nadi بدل owner. آمنة تتشغّل أكتر من مرة.
do $$
declare
  target text := 'nadi';
  current_owner text;
begin
  select username into current_owner
    from servants
   where role = 'owner'
   order by created_at
   limit 1;

  if current_owner is null then
    raise notice 'مفيش حساب مالك لسه — الهجرة مش هتعمل حاجة';
    return;
  end if;

  if lower(current_owner) = target then
    raise notice 'يوزر المالك % بالفعل', target;
    return;
  end if;

  if exists (select 1 from servants where lower(username) = target) then
    raise exception 'اليوزر % مستخدم بحساب تاني — مش هنغيّر', target;
  end if;

  update servants set username = target where id in (
    select id from servants where role = 'owner' and lower(username) = lower(current_owner)
  );
  raise notice 'اتغير يوزر المالك من % لـ%', current_owner, target;
end $$;
