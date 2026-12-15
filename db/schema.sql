-- خدمة أنبا إبرام — سكيما الحتة الأولى (Neon / Postgres 14+)
-- التشغيل: psql "$DATABASE_URL" -f db/schema.sql
-- ملحوظة: gen_random_uuid() موجود جوه Postgres من نسخة ١٣، فمش محتاجين pgcrypto.
-- كل الجداول فيها فرع (branch_id) عشان العزل بين الفروع يبقى في الداتا نفسها.


-- ١. الفرع
create table if not exists branches (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  responsible_name text,
  phone text,
  created_at timestamptz not null default now()
);

-- ٢. الخادم + حساب الدخول
-- role: servant = خادم، branch_admin = أمين فرع، service_admin = أمين الخدمة أو مساعده،
--       priest = كاهن أمين مساعد (قراءة بس)
create table if not exists servants (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid references branches(id) on delete set null, -- المالك مالوش فرع
  name text not null,
  birth_date date,
  college text,
  town text,
  country text,
  father_of_confession text,
  study_year text,
  section text check (section is null or section in ('boys', 'girls')),
  graduated boolean not null default false,
  phone text,
  role text not null default 'servant'
    check (role in ('owner', 'servant', 'branch_admin', 'service_admin', 'priest')),
  username text not null,
  password_hash text not null,
  password_salt text not null,
  password_iterations integer not null default 210000,
  must_change_password boolean not null default true,
  is_active boolean not null default true,
  token_version integer not null default 1,
  created_at timestamptz not null default now()
);
create unique index if not exists servants_username_key on servants (lower(username));
create index if not exists servants_branch_idx on servants (branch_id);
-- الفرع ممكن يكون ليه أكتر من مسؤول (اتفتح في الهجرة ٠٠٣)

-- ٣. المكان (الشقة)
create table if not exists places (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid references branches(id) on delete cascade, -- حذف الفرع بيمسح أماكنه
  address text not null,
  floor text,
  apartment_no text,
  lat double precision,
  lon double precision,
  accuracy_m double precision,
  notes text,
  building_no text,
  section text check (section is null or section in ('boys', 'girls')),
  details_updated_by uuid references servants(id),
  details_updated_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists places_branch_idx on places (branch_id);

-- سجل تغييرات موقع المكان: مين غيّره وامتى، وإمكانية الرجوع للقديم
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

-- المسؤول الدائم عن المكان (بيتعبى منه الإسناد في الحملة)
create table if not exists place_servants (
  place_id uuid not null references places(id) on delete cascade,
  servant_id uuid not null references servants(id) on delete cascade,
  is_primary boolean not null default true,
  primary key (place_id, servant_id)
);

-- ٤. المخدومين اللي في المكان
create table if not exists people (
  id uuid primary key default gen_random_uuid(),
  place_id uuid not null references places(id) on delete cascade,
  name text not null,
  phone text,
  college text,
  study_year text,
  town text,
  relation text,
  country text,
  father_of_confession text,
  birth_date date,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists people_place_idx on people (place_id);

-- ٥. حملة الافتقاد
create table if not exists campaigns (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid references branches(id) on delete cascade,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  status text not null default 'open' check (status in ('open', 'closed')),
  section text check (section is null or section in ('boys', 'girls')),
  opened_by uuid references servants(id),
  closed_by uuid references servants(id),
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint campaigns_dates_check check (ends_on >= starts_on)
);
create index if not exists campaigns_branch_status_idx on campaigns (branch_id, status);

-- ٦. الإسناد: المكان ده على الخادم ده في الحملة دي
create table if not exists assignments (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references campaigns(id) on delete cascade,
  place_id uuid not null references places(id) on delete cascade,
  servant_id uuid not null references servants(id) on delete cascade,
  is_primary boolean not null default true,
  assigned_by uuid references servants(id),
  created_at timestamptz not null default now()
);
-- مكان واحد ليه خادم أساسي واحد في الحملة
create unique index if not exists assignments_campaign_place_primary_key
  on assignments (campaign_id, place_id) where is_primary;
create index if not exists assignments_servant_idx on assignments (campaign_id, servant_id);

-- ٧. الزيارة (تسجيل الافتقاد)
-- client_id بيتولد على الموبايل عشان لو النت قطع والإرسال اتكرر مايتعملش زيارتين
create table if not exists visits (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid references assignments(id) on delete cascade, -- الإسناد السنوي بقى على المكان، فده اختياري
  campaign_id uuid not null references campaigns(id) on delete cascade,
  place_id uuid not null references places(id) on delete cascade,
  servant_id uuid not null references servants(id) on delete cascade,
  visited_at timestamptz not null default now(),
  notes text,
  client_id text not null,
  created_at timestamptz not null default now()
);
create unique index if not exists visits_client_id_key on visits (servant_id, client_id);
create index if not exists visits_assignment_idx on visits (assignment_id);

-- مين كان موجود في الزيارة
create table if not exists visit_people (
  visit_id uuid not null references visits(id) on delete cascade,
  person_id uuid not null references people(id) on delete cascade,
  primary key (visit_id, person_id)
);

-- ٨. حضور الخدام
-- يوم حضور: الأمين بيفتح يوم جديد، وبيتسجل فيه حالة كل خادم
create table if not exists attendance_days (
  branch_id uuid not null references branches(id) on delete cascade,
  section text not null default 'boys' check (section in ('boys', 'girls')),
  day date not null,
  created_by uuid references servants(id),
  created_at timestamptz not null default now(),
  primary key (branch_id, section, day)
);

create table if not exists attendance (
  id uuid primary key default gen_random_uuid(),
  servant_id uuid not null references servants(id) on delete cascade,
  day date not null,
  status text not null default 'present' check (status in ('present', 'absent', 'excused')),
  recorded_by uuid references servants(id),
  note text,
  created_at timestamptz not null default now(),
  unique (servant_id, day)
);
