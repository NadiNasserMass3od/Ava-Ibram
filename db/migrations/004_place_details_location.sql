-- هجرة ٤: تفاصيل المكان، وسجل تغييرات الموقع (مين غيّره وامتى، وإمكانية الرجوع)

alter table places add column if not exists building_no text;
alter table places add column if not exists details_updated_by uuid references servants(id);
alter table places add column if not exists details_updated_at timestamptz;

create table if not exists place_location_changes (
  id uuid primary key default gen_random_uuid(),
  place_id uuid not null references places(id) on delete cascade,
  lat double precision not null,
  lon double precision not null,
  accuracy_m double precision,
  prev_lat double precision,
  prev_lon double precision,
  prev_accuracy_m double precision,
  changed_by uuid references servants(id),
  changed_at timestamptz not null default now(),
  restored boolean not null default false
);
create index if not exists place_location_changes_idx on place_location_changes (place_id, changed_at desc);
