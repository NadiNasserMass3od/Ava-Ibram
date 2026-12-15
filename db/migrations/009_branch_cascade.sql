-- حذف الفرع نهائي بيمسح كل اللي عليه، فالمفاتيح دي بتتحذف مع بعض (cascade)
alter table places drop constraint if exists places_branch_id_fkey;
alter table places add constraint places_branch_id_fkey
  foreign key (branch_id) references branches(id) on delete cascade;

alter table campaigns drop constraint if exists campaigns_branch_id_fkey;
alter table campaigns add constraint campaigns_branch_id_fkey
  foreign key (branch_id) references branches(id) on delete cascade;

alter table visits drop constraint if exists visits_place_id_fkey;
alter table visits add constraint visits_place_id_fkey
  foreign key (place_id) references places(id) on delete cascade;

alter table assignments drop constraint if exists assignments_place_id_fkey;
alter table assignments add constraint assignments_place_id_fkey
  foreign key (place_id) references places(id) on delete cascade;

-- حساب المالك على الفرع يفضل موجود لما الفرع يتحذف (يبقى من غير فرع)
alter table servants drop constraint if exists servants_branch_id_fkey;
alter table servants add constraint servants_branch_id_fkey
  foreign key (branch_id) references branches(id) on delete set null;

-- الزيارات والإسنادات بتتمسح مع حساب الخادم اللي على الفرع
alter table visits drop constraint if exists visits_servant_id_fkey;
alter table visits add constraint visits_servant_id_fkey
  foreign key (servant_id) references servants(id) on delete cascade;

alter table assignments drop constraint if exists assignments_servant_id_fkey;
alter table assignments add constraint assignments_servant_id_fkey
  foreign key (servant_id) references servants(id) on delete cascade;
