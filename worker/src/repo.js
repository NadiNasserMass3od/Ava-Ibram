// كل الاستعلامات هنا. القاعدة الأساسية: servant_id و branch_id دايماً جايين من التوكن،
// ومش بناخدهم من التطبيق أبداً.

export function percent(done, total) {
  if (!total) return 0;
  return Math.round((done * 100) / total);
}

export async function findUserByUsername(sql, username) {
  const rows = await sql`
    select s.*, b.name as branch_name
    from servants s
    left join branches b on b.id = s.branch_id
    where lower(s.username) = lower(${username})
    limit 1
  `;
  return rows[0] ?? null;
}

export async function getServant(sql, id) {
  const rows = await sql`
    select s.id, s.name, s.username, s.role, s.branch_id, s.is_active, s.token_version,
           s.must_change_password, s.phone, s.birth_date, s.country, s.father_of_confession,
           s.college, s.study_year, s.section,
           b.name as branch_name
    from servants s
    left join branches b on b.id = s.branch_id
    where s.id = ${id}::uuid
    limit 1
  `;
  return rows[0] ?? null;
}

export async function getServantAuth(sql, id) {
  const rows = await sql`select * from servants where id = ${id}::uuid limit 1`;
  return rows[0] ?? null;
}

// الخادم بيعدّل بياناته هو — مفيش branch_id ولا role هنا، دول مش بتاعته
export async function updateSelf(sql, id, fields) {
  const has = (key) => Object.prototype.hasOwnProperty.call(fields, key);
  const hasPhone = has('phone');
  const hasBirth = has('birth_date');
  const hasCountry = has('country');
  const hasConfession = has('father_of_confession');
  const hasCollege = has('college');
  const hasStudyYear = has('study_year');
  const rows = await sql`
    update servants
       set name = coalesce(${fields.name ?? null}, name),
           username = coalesce(${fields.username ?? null}, username),
           phone = case when ${hasPhone} then ${fields.phone ?? null} else phone end,
           birth_date = case when ${hasBirth} then ${fields.birth_date ?? null}::date else birth_date end,
           country = case when ${hasCountry} then ${fields.country ?? null} else country end,
           father_of_confession = case when ${hasConfession} then ${fields.father_of_confession ?? null} else father_of_confession end,
           college = case when ${hasCollege} then ${fields.college ?? null} else college end,
           study_year = case when ${hasStudyYear} then ${fields.study_year ?? null} else study_year end
     where id = ${id}::uuid
    returning name, username, phone, birth_date, country, father_of_confession, college, study_year
  `;
  return rows[0] ?? null;
}

export async function updatePassword(sql, id, hash, salt, iterations) {
  const rows = await sql`
    update servants
       set password_hash = ${hash},
           password_salt = ${salt},
           password_iterations = ${iterations},
           must_change_password = false,
           token_version = token_version + 1
     where id = ${id}::uuid
    returning token_version
  `;
  return rows[0] ?? null;
}

// الحملات المفتوحة للخادم. أماكنه بتيجي من الإسناد السنوي (place_servants)،
// والحملة بقت مجرد لفة بتاريخ فتح وقفل بيسجل عليها زياراته.
export async function openCampaignsForServant(sql, servantId, branchId, today, section = null) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status,
           (c.ends_on < ${today}::date) as ended,
           (select count(*) from place_servants ps
              join places p on p.id = ps.place_id
             where ps.servant_id = ${servantId}::uuid and p.is_active)::int as places_total,
           (select count(distinct v.place_id) from visits v
             where v.campaign_id = c.id and v.servant_id = ${servantId}::uuid)::int as places_done
    from campaigns c
    where c.status = 'open'
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    order by c.starts_on desc, c.name
  `;
  return rows.map(withProgress);
}

export async function openCampaignsForAdmin(sql, branchId, today, section = null) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status, c.branch_id, b.name as branch_name,
           (c.ends_on < ${today}::date) as ended,
           (select count(*) from places p
             where p.is_active and p.branch_id = c.branch_id
               and (${section}::text is null or coalesce(p.section, 'boys') = ${section}))::int as places_total,
           (select count(distinct v.place_id) from visits v join places p on p.id = v.place_id
             where v.campaign_id = c.id
               and (${section}::text is null or coalesce(p.section, 'boys') = ${section}))::int as places_done,
           (select count(distinct ps.servant_id)
              from place_servants ps join places p on p.id = ps.place_id
             where p.branch_id = c.branch_id
               and (${section}::text is null or coalesce(p.section, 'boys') = ${section}))::int as servants_count
    from campaigns c
    join branches b on b.id = c.branch_id
    where c.status = 'open'
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    order by c.starts_on desc, c.name
  `;
  return rows.map(withProgress);
}

function withProgress(r) {
  return {
    ...r,
    ended: r.ended === true,
    visits_open: r.status === 'open' && r.ended !== true,
    places_left: Math.max(r.places_total - r.places_done, 0),
    percent: percent(r.places_done, r.places_total),
  };
}

// أماكن الخادم من الإسناد السنوي. لو في حملة، بنحسب الزيارة اللي جواها.
export async function listPlacesForServant(sql, campaignId, servantId) {
  return await sql`
    select p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.notes,
           (select count(*) from people pp where pp.place_id = p.id and pp.is_active)::int as people_count,
           lv.visited_at,
           (lv.visited_at is not null) as done,
           (select string_agg(distinct s2.name, '، ')
              from place_servants ps2 join servants s2 on s2.id = ps2.servant_id
             where ps2.place_id = p.id and ps2.servant_id <> ${servantId}::uuid) as companions
    from place_servants ps
    join places p on p.id = ps.place_id
    left join lateral (
      select max(v.visited_at) as visited_at
      from visits v
      where v.place_id = p.id
        and v.servant_id = ${servantId}::uuid
        and (${campaignId}::uuid is null or v.campaign_id = ${campaignId}::uuid)
    ) lv on true
    where ps.servant_id = ${servantId}::uuid
      and p.is_active
    order by p.address
  `;
}

export async function listPlacesForAdmin(sql, campaignId, branchId, section = null) {
  return await sql`
    select p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.notes, p.section,
           (select count(*) from people pp where pp.place_id = p.id and pp.is_active)::int as people_count,
           (select string_agg(distinct s2.name, '، ')
              from place_servants ps join servants s2 on s2.id = ps.servant_id
             where ps.place_id = p.id) as servant_name,
           (select max(v.visited_at) from visits v
             where v.place_id = p.id
               and (${campaignId}::uuid is null or v.campaign_id = ${campaignId}::uuid)) as visited_at
    from places p
    where p.is_active
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
    order by p.address
  `;
}

export async function placeForServant(sql, campaignId, placeId, servantId) {
  const rows = await sql`
    select ps.servant_id, ps.is_primary,
           p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.accuracy_m, p.notes,
           c.id as campaign_id, c.name as campaign_name, c.status as campaign_status, c.ends_on as campaign_ends_on,
           (select string_agg(distinct s2.name, '، ')
              from place_servants ps2 join servants s2 on s2.id = ps2.servant_id
             where ps2.place_id = p.id and ps2.servant_id <> ps.servant_id) as companions
    from place_servants ps
    join places p on p.id = ps.place_id
    left join campaigns c on c.id = ${campaignId}::uuid
    where ps.place_id = ${placeId}::uuid
      and ps.servant_id = ${servantId}::uuid
      and p.is_active
    limit 1
  `;
  return rows[0] ?? null;
}

export async function placeForAdmin(sql, campaignId, placeId, branchId, section = null) {
  const rows = await sql`
    select (select ps.servant_id from place_servants ps
             where ps.place_id = p.id order by ps.is_primary desc limit 1) as servant_id,
           (select string_agg(s.name, '، ' order by s.name)
              from place_servants ps join servants s on s.id = ps.servant_id
             where ps.place_id = p.id) as servant_name,
           p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.accuracy_m, p.notes,
           c.id as campaign_id, c.name as campaign_name, c.status as campaign_status, c.ends_on as campaign_ends_on
    from places p
    left join campaigns c on c.id = ${campaignId}::uuid
    where p.id = ${placeId}::uuid
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
    limit 1
  `;
  return rows[0] ?? null;
}

export async function listPeople(sql, placeId) {
  return await sql`
    select id, name, phone, college, study_year, town, country, father_of_confession, birth_date
    from people
    where place_id = ${placeId}::uuid and is_active
    order by name
  `;
}

export async function lastVisit(sql, placeId, campaignId) {
  const rows = await sql`
    select v.id, v.visited_at, v.notes,
           coalesce((
             select json_agg(pp.name order by pp.name)
             from visit_people vp join people pp on pp.id = vp.person_id
             where vp.visit_id = v.id
           ), '[]'::json) as present
    from visits v
    where v.place_id = ${placeId}::uuid
      and (${campaignId}::uuid is null or v.campaign_id = ${campaignId}::uuid)
    order by v.visited_at desc
    limit 1
  `;
  return rows[0] ?? null;
}

export async function insertVisit(sql, { assignmentId, campaignId, placeId, servantId, notes, clientId }) {
  const rows = await sql`
    insert into visits (assignment_id, campaign_id, place_id, servant_id, notes, client_id)
    values (${assignmentId}::uuid, ${campaignId}::uuid, ${placeId}::uuid, ${servantId}::uuid, ${notes}, ${clientId})
    on conflict (servant_id, client_id) do nothing
    returning id, visited_at
  `;
  if (rows[0]) return { ...rows[0], created: true };
  const existing = await sql`
    select id, visited_at from visits
    where servant_id = ${servantId}::uuid and client_id = ${clientId}
    limit 1
  `;
  return existing[0] ? { ...existing[0], created: false } : null;
}

// بنسجل بس الناس اللي فعلاً في المكان ده، حتى لو التطبيق بعت ID من مكان تاني
export async function insertVisitPeople(sql, visitId, placeId, personIdsCsv) {
  const rows = await sql`
    insert into visit_people (visit_id, person_id)
    select ${visitId}::uuid, p.id
    from people p
    where p.place_id = ${placeId}::uuid
      and p.is_active
      and p.id::text = any(string_to_array(${personIdsCsv}, ','))
    on conflict do nothing
    returning person_id
  `;
  return rows.length;
}

export async function savePlaceLocation(sql, placeId, lat, lon, accuracy) {
  const rows = await sql`
    update places
       set lat = ${lat}, lon = ${lon}, accuracy_m = ${accuracy}, updated_at = now()
     where id = ${placeId}::uuid
    returning id
  `;
  return rows[0] ?? null;
}

export async function createCampaign(sql, { branchId, name, startsOn, endsOn, openedBy, section = 'boys' }) {
  const rows = await sql`
    insert into campaigns (branch_id, name, starts_on, ends_on, status, opened_by, section)
    values (${branchId}::uuid, ${name}, ${startsOn}::date, ${endsOn}::date, 'open', ${openedBy}::uuid, ${section})
    returning id, name, starts_on, ends_on, status
  `;
  return rows[0] ?? null;
}

export async function closeCampaign(sql, campaignId, userId, branchId) {
  const rows = await sql`
    update campaigns
       set status = 'closed', closed_by = ${userId}::uuid, closed_at = now()
     where id = ${campaignId}::uuid
       and status = 'open'
       and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
    returning id, status
  `;
  return rows[0] ?? null;
}

export async function extendCampaign(sql, campaignId, newEndsOn, branchId) {
  const rows = await sql`
    update campaigns
       set ends_on = ${newEndsOn}::date
     where id = ${campaignId}::uuid
       and status = 'open'
       and ends_on <= ${newEndsOn}::date
       and starts_on <= ${newEndsOn}::date
       and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
    returning id, name, starts_on, ends_on, status
  `;
  return rows[0] ?? null;
}

// تعديل الافتقاد: الاسم والتواريخ (مدّ أو تقصير) — الأمين على فرعه وقسمه بس
export async function updateCampaign(sql, { campaignId, branchId, section = null, name, startsOn, endsOn }) {
  const rows = await sql`
    update campaigns c
       set name = ${name},
           starts_on = ${startsOn}::date,
           ends_on = ${endsOn}::date
     where c.id = ${campaignId}::uuid
       and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
       and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    returning id, name, starts_on, ends_on, status
  `;
  return rows[0] ?? null;
}

// اللي هيتمسح مع الافتقاد: الإسناد، الزيارات، والنفر اللي اتسجلوا فيها
export async function campaignDeletePreview(sql, { campaignId, branchId, section = null }) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status,
           (select count(*) from assignments a where a.campaign_id = c.id)::int as assignments,
           (select count(distinct a.place_id) from assignments a where a.campaign_id = c.id)::int as places,
           (select count(distinct a.servant_id) from assignments a where a.campaign_id = c.id)::int as servants,
           (select count(*) from visits v where v.campaign_id = c.id)::int as visits,
           (select count(*) from visit_people vp
              join visits v on v.id = vp.visit_id
             where v.campaign_id = c.id)::int as people
    from campaigns c
    where c.id = ${campaignId}::uuid
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
  `;
  return rows[0] ?? null;
}

// حذف الافتقاد نهائي: الزيارات والإسناد بيتشالوا معاه (visit_people بتمشي ورا الزيارة)
export async function deleteCampaign(sql, { campaignId, branchId, section = null }) {
  const rows = await sql`
    with target as (
      select c.id from campaigns c
       where c.id = ${campaignId}::uuid
         and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
         and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    ),
    d_visits as (delete from visits where campaign_id in (select id from target) returning 1),
    d_assign as (delete from assignments where campaign_id in (select id from target) returning 1),
    d_campaign as (delete from campaigns where id in (select id from target) returning id, name)
    select (select count(*) from d_campaign)::int as deleted,
           (select count(*) from d_assign)::int as assignments,
           (select count(*) from d_visits)::int as visits,
           (select name from d_campaign limit 1) as name
  `;
  return rows[0] ?? null;
}

export async function getCampaign(sql, campaignId, branchId, section = null) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status, c.branch_id
    from campaigns c
    where c.id = ${campaignId}::uuid
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    limit 1
  `;
  return rows[0] ?? null;
}

// الإسناد السنوي: المكان لخادم أو أكتر، ومش مربوط بحملة
export async function assignPlaceServant(sql, { placeId, servantId, branchId, isPrimary = false }) {
  const rows = await sql`
    insert into place_servants (place_id, servant_id, is_primary)
    select ${placeId}::uuid, ${servantId}::uuid, ${isPrimary}
    where exists (select 1 from places p
                   where p.id = ${placeId}::uuid and p.is_active
                     and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid))
      and exists (select 1 from servants s
                   where s.id = ${servantId}::uuid and s.is_active
                     and s.role = 'servant'
                     and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
                     -- مفيش ربط بين الأولاد والبنات: الخادم بيتسند على مكان قسمه بس
                     and coalesce(s.section, 'boys') = (select coalesce(p2.section, 'boys')
                                                          from places p2 where p2.id = ${placeId}::uuid))
    on conflict (place_id, servant_id) do update set is_primary = excluded.is_primary
    returning place_id, servant_id, is_primary
  `;
  return rows[0] ?? null;
}

export async function unassignPlaceServant(sql, { placeId, servantId, branchId }) {
  const rows = await sql`
    delete from place_servants ps
     using places p
     where ps.place_id = p.id
       and ps.place_id = ${placeId}::uuid
       and ps.servant_id = ${servantId}::uuid
       and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
    returning ps.place_id
  `;
  return rows[0] ?? null;
}

export async function listServants(sql, branchId, section = null) {
  return await sql`
    select id, name, username, role, phone, section
    from servants
    where is_active
      and role = 'servant'
      and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(section, 'boys') = ${section})
    order by name
  `;
}

// ================= المالك (كل الفروع) =================

export async function listBranchesWithStats(sql) {
  return await sql`
    select b.id, b.name, b.responsible_name, b.phone,
           (select string_agg(s.name, '، ' order by s.name) from servants s
             where s.branch_id = b.id and s.role = 'branch_admin' and s.is_active) as admin_names,
           (select count(*) from servants s
             where s.branch_id = b.id and s.role = 'branch_admin' and s.is_active)::int as admins_count,
           (select s.name from servants s
             where s.branch_id = b.id and s.role = 'branch_admin' and s.is_active
             order by s.created_at limit 1) as admin_name,
           (select s.username from servants s
             where s.branch_id = b.id and s.role = 'branch_admin' and s.is_active
             order by s.created_at limit 1) as admin_username,
           (select count(*) from places p where p.branch_id = b.id and p.is_active)::int as places,
           (select count(*) from people pe join places p on p.id = pe.place_id
             where p.branch_id = b.id and pe.is_active)::int as people,
           (select count(*) from servants s
             where s.branch_id = b.id and s.is_active and s.role = 'servant')::int as servants,
           (select count(*) from campaigns c where c.branch_id = b.id)::int as campaigns,
           (select count(*) from visits v join campaigns c on c.id = v.campaign_id
             where c.branch_id = b.id)::int as visits,
           coalesce((
             select json_agg(json_build_object(
                      'section', sec.section,
                      'places', (select count(*) from places p
                                  where p.is_active and p.branch_id = b.id
                                    and coalesce(p.section, 'boys') = sec.section),
                      'people', (select count(*) from people pe join places p on p.id = pe.place_id
                                  where pe.is_active and p.is_active and p.branch_id = b.id
                                    and coalesce(p.section, 'boys') = sec.section),
                      'servants', (select count(*) from servants s2
                                    where s2.is_active and s2.branch_id = b.id
                                      and s2.role = 'servant'
                                      and coalesce(s2.section, 'boys') = sec.section),
                      'admins', (select count(*) from servants s4
                                  where s4.is_active and s4.branch_id = b.id
                                    and s4.role = 'branch_admin'
                                    and coalesce(s4.section, 'boys') = sec.section),
                      'campaigns', (select count(*) from campaigns c2
                                     where c2.branch_id = b.id
                                       and coalesce(c2.section, 'boys') = sec.section),
                      'visits', (select count(*) from visits v2
                                   join campaigns c3 on c3.id = v2.campaign_id
                                  where c3.branch_id = b.id
                                    and coalesce(c3.section, 'boys') = sec.section)
                    ) order by sec.section)
             from (values ('boys'), ('girls')) as sec(section)
           ), '[]'::json) as sections_detail
    from branches b
    order by b.name
  `;
}

// ---------- أعياد الميلاد ----------

// كل الخدام والأمناء على الفرع اللي عندهم تاريخ ميلاد مسجل
export async function birthdaysForBranch(sql, branchId, section = null) {
  return await sql`
    select s.id, s.name, s.phone, s.role, s.section, s.birth_date
    from servants s
    where s.is_active
      and s.role <> 'owner'
      and s.birth_date is not null
      and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(s.section, 'boys') = ${section})
    order by extract(month from s.birth_date), extract(day from s.birth_date)
  `;
}

export async function createBranch(sql, { name, responsibleName, phone }) {
  const rows = await sql`
    insert into branches (name, responsible_name, phone)
    values (${name}, ${responsibleName}, ${phone})
    returning id, name, responsible_name, phone
  `;
  return rows[0] ?? null;
}

export async function getBranch(sql, id) {
  const rows = await sql`select id, name, responsible_name, phone from branches where id = ${id}::uuid limit 1`;
  return rows[0] ?? null;
}

export async function activeBranchAdmin(sql, branchId) {
  const rows = await sql`
    select id, name, username from servants
    where branch_id = ${branchId}::uuid and role = 'branch_admin' and is_active
    order by created_at desc limit 1
  `;
  return rows[0] ?? null;
}

export async function deactivateBranchAdmins(sql, branchId) {
  await sql`
    update servants
       set is_active = false,
           token_version = token_version + 1,
           username = left(username, 24) || '~del-' || substr(replace(id::text, '-', ''), 1, 8)
     where branch_id = ${branchId}::uuid and role = 'branch_admin' and is_active
  `;
}

export async function insertServant(sql, { branchId, name, role, username, passwordHash, salt, iterations, phone, section = null, mustChange = true }) {
  try {
    const rows = await sql`
      insert into servants (branch_id, name, role, username, password_hash, password_salt,
                            password_iterations, must_change_password, phone, section)
      values (${branchId}::uuid, ${name}, ${role}, ${username}, ${passwordHash}, ${salt},
              ${iterations}, ${mustChange}, ${phone}, ${section})
      returning id, name, username, role, branch_id, section
    `;
    return rows[0] ?? null;
  } catch (e) {
    // قيد فريد اتضرب (23505). بنفرّق: اليوزرنيم محجوز ولا قيد تاني
    const detail = `${e?.constraint ?? ''} ${e?.message ?? ''}`;
    if (e && (e.code === '23505' || /duplicate key|unique/i.test(detail))) {
      return { conflict: /username/i.test(detail) ? 'username' : 'duplicate' };
    }
    throw e;
  }
}

export async function listBranchServants(sql, branchId, section = null) {
  return await sql`
    select id, name, username, role, phone, is_active, must_change_password, section,
           college, study_year, country, father_of_confession, birth_date,
           (select count(*) from assignments a where a.servant_id = servants.id)::int as assignments
    from servants
    where (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
      and role = 'servant'
      and (${section}::text is null or coalesce(section, 'boys') = ${section})
    order by is_active desc, name
  `;
}

export async function setServantActive(sql, id, active, branchId) {
  const rows = await sql`
    update servants
       set is_active = ${active}, token_version = token_version + 1
     where id = ${id}::uuid
       and role <> 'owner'
       and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
    returning id, is_active
  `;
  return rows[0] ?? null;
}

export async function listCampaignsAll(sql, branchId, section = null) {
  return await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status, b.name as branch_name,
           (select count(distinct a.place_id) from assignments a where a.campaign_id = c.id)::int as places_total,
           (select count(distinct v.place_id) from visits v where v.campaign_id = c.id)::int as places_done,
           (select count(distinct a.servant_id) from assignments a where a.campaign_id = c.id)::int as servants_count
    from campaigns c
    join branches b on b.id = c.branch_id
    where (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(c.section, 'boys') = ${section})
    order by c.starts_on desc, c.name
  `;
}

export async function createPlace(sql, { branchId, address, floor, apartmentNo, lat, lon, notes, section = null }) {
  const rows = await sql`
    insert into places (branch_id, address, floor, apartment_no, lat, lon, notes, section)
    values (${branchId}::uuid, ${address}, ${floor}, ${apartmentNo}, ${lat}, ${lon}, ${notes}, ${section})
    returning id, address, section
  `;
  return rows[0] ?? null;
}

export async function addPerson(sql, { placeId, name, phone, college, studyYear, town }) {
  const rows = await sql`
    insert into people (place_id, name, phone, college, study_year, town)
    select ${placeId}::uuid, ${name}, ${phone}, ${college}, ${studyYear}, ${town}
    where exists (select 1 from places p where p.id = ${placeId}::uuid)
    returning id, name, college, study_year, town
  `;
  return rows[0] ?? null;
}

export async function visitLog(sql, { branchId, campaignId, limit = 200, section = null }) {
  return await sql`
    select v.id, v.visited_at, v.notes,
           c.name as campaign_name, p.address, p.apartment_no,
           s.name as servant_name,
           coalesce((
             select json_agg(pp.name order by pp.name)
             from visit_people vp join people pp on pp.id = vp.person_id
             where vp.visit_id = v.id
           ), '[]'::json) as present
    from visits v
    join campaigns c on c.id = v.campaign_id
    join places p on p.id = v.place_id
    join servants s on s.id = v.servant_id
    where (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
      and (${campaignId}::uuid is null or v.campaign_id = ${campaignId}::uuid)
      and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
    order by v.visited_at desc
    limit ${Math.min(Number(limit) || 200, 500)}
  `;
}

export async function attendanceForDay(sql, { branchId, day, section = null }) {
  return await sql`
    select s.id as servant_id, s.name, s.role,
           coalesce(s.section, 'boys') as section,
           coalesce(a.status, 'not_set') as status, a.note
    from servants s
    left join attendance a on a.servant_id = s.id and a.day = ${day}::date
    where s.is_active and s.role in ('servant', 'branch_admin')
      and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(s.section, 'boys') = ${section})
    order by s.name
  `;
}

export async function upsertAttendance(sql, { servantId, day, status, recordedBy, note }) {
  const rows = await sql`
    insert into attendance (servant_id, day, status, recorded_by, note)
    select ${servantId}::uuid, ${day}::date, ${status}, ${recordedBy}::uuid, ${note}
    where exists (select 1 from servants s where s.id = ${servantId}::uuid and s.is_active)
    on conflict (servant_id, day) do update
      set status = excluded.status, recorded_by = excluded.recorded_by, note = excluded.note
    returning servant_id, day, status
  `;
  return rows[0] ?? null;
}

export async function ownerOverview(sql) {
  const rows = await sql`
    select (select count(*) from branches)::int as branches,
           (select count(*) from servants where role = 'branch_admin' and is_active)::int as admins,
           (select count(*) from servants where role = 'servant' and is_active)::int as servants,
           (select count(*) from places where is_active)::int as places,
           (select count(*) from people where is_active)::int as people,
           (select count(*) from campaigns)::int as campaigns,
           (select count(*) from visits)::int as visits,
           (select max(visited_at) from visits) as last_visit
  `;
  return rows[0] ?? null;
}

export async function placeBranch(sql, placeId) {
  const rows = await sql`select branch_id from places where id = ${placeId}::uuid limit 1`;
  return rows[0]?.branch_id ?? null;
}

export async function servantBranch(sql, servantId) {
  const rows = await sql`select branch_id, role, is_active from servants where id = ${servantId}::uuid limit 1`;
  return rows[0] ?? null;
}

export async function usernameTaken(sql, username, excludeId = null) {
  const rows = await sql`
    select 1 from servants
    where lower(username) = lower(${username})
      and (${excludeId}::uuid is null or id <> ${excludeId}::uuid)
    limit 1`;
  return rows.length > 0;
}

export async function countOwners(sql) {
  const rows = await sql`select count(*)::int as n from servants where role = 'owner'`;
  return rows[0]?.n ?? 0;
}

export async function listBranchPlaces(sql, branchId, section = null) {
  return await sql`
    select p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.is_active, p.section,
           (select count(*) from people pe where pe.place_id = p.id and pe.is_active)::int as people,
           coalesce((
             select json_agg(json_build_object('id', s.id, 'name', s.name) order by s.name)
             from place_servants ps join servants s on s.id = ps.servant_id
             where ps.place_id = p.id
           ), '[]'::json) as servants
    from places p
    where p.is_active
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
    order by p.address
  `;
}


// ---------- مسؤولو الفرع (أكتر من واحد) ----------

// ---------- كل الحسابات (للمالك) ----------

// كل الحسابات على كل الفروع + عدد الحاجات المربوطة بكل حساب
// (بنستخدمه في النسخة الاحتياطية قبل أي مسح، وفي العرض قبل التنفيذ)
export async function listAllAccounts(sql) {
  return await sql`
    select s.id, s.name, s.username, s.role, s.phone, s.section, s.is_active,
           s.must_change_password, s.branch_id, b.name as branch_name, s.created_at,
           (select count(*) from visits v where v.servant_id = s.id)::int as visits,
           (select count(*) from assignments a where a.servant_id = s.id)::int as assignments,
           (select count(*) from place_servants ps where ps.servant_id = s.id)::int as place_servants,
           (select count(*) from attendance at where at.servant_id = s.id)::int as attendance
    from servants s
    left join branches b on b.id = s.branch_id
    order by (s.role = 'owner') desc, b.name nulls first, s.name
  `;
}

// تعطيل كل الحسابات ما عدا المالك (وتفضية اليوزرنيم عشان يتعمل حساب جديد بنفس الاسم).
// مابنمسحش صفوف: الزيارات والإسنادات ومسؤوليات الأماكن والحضور كلها بتفضل زي ما هي.
export async function purgeAccountsExcept(sql, keepUsernames = []) {
  const keep = keepUsernames.map((u) => String(u).toLowerCase());
  const rows = await sql`
    update servants
       set is_active = false,
           token_version = token_version + 1,
           username = left(username, 24) || '~del-' || substr(replace(id::text, '-', ''), 1, 8)
     where role <> 'owner'
       and is_active
       and not (lower(username) = any(${keep}::text[]))
    returning id, name, username, role
  `;
  return rows;
}

export async function listBranchAdmins(sql, branchId) {
  return await sql`
    select id, name, username, phone, must_change_password, created_at, section
    from servants
    where branch_id = ${branchId}::uuid and role = 'branch_admin' and is_active
    order by coalesce(section, 'boys'), created_at
  `;
}

// شيل أمين الفرع: الحساب بيتعطّل واليوزرنيم بيتفضّى (بيتغيّر لاسم داخلي)،
// عشان يقدر المالك يعمل أمين جديد بنفس اليوزرنيم، وبيانات الفرع مابتتأثرش.
export async function deactivateBranchAdmin(sql, branchId, servantId) {
  const rows = await sql`
    update servants
       set is_active = false,
           token_version = token_version + 1,
           username = left(username, 24) || '~del-' || substr(replace(id::text, '-', ''), 1, 8)
     where id = ${servantId}::uuid
       and branch_id = ${branchId}::uuid
       and role = 'branch_admin'
       and is_active
    returning id, name
  `;
  return rows[0] ?? null;
}

// ---------- أيام الحضور ----------

export async function ensureAttendanceDay(sql, { branchId, section, day, createdBy }) {
  const rows = await sql`
    insert into attendance_days (branch_id, section, day, created_by)
    select ${branchId}::uuid, ${section ?? 'boys'}, ${day}::date, ${createdBy}::uuid
    where ${branchId}::uuid is not null
    on conflict (branch_id, section, day) do nothing
    returning day, section
  `;
  return rows[0] ?? null;
}

// حذف يوم حضور بالكامل: الحالات + اليوم نفسه. أمين الفرع على فرعه بس.
export async function deleteAttendanceDay(sql, { branchId, day }) {
  const removed = await sql`
    delete from attendance a
     using servants s
     where s.id = a.servant_id
       and a.day = ${day}::date
       and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
    returning a.servant_id
  `;
  const dayRow = await sql`
    delete from attendance_days d
     where d.day = ${day}::date
       and (${branchId}::uuid is null or d.branch_id = ${branchId}::uuid)
    returning d.day
  `;
  if (removed.length === 0 && dayRow.length === 0) return null;
  return { rows: removed.length, day: dayRow.length > 0 };
}

export async function listAttendanceDays(sql, branchId, section = null) {
  return await sql`
    with days as (
      select d.day, d.section from attendance_days d
       where (${branchId}::uuid is null or d.branch_id = ${branchId}::uuid)
         and (${section}::text is null or d.section = ${section})
      union
      select a.day, coalesce(s.section, 'boys') from attendance a
        join servants s on s.id = a.servant_id
       where (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
         and (${section}::text is null or coalesce(s.section, 'boys') = ${section})
    )
    select days.day, days.section,
           (select count(*) from attendance a join servants s on s.id = a.servant_id
             where a.day = days.day and a.status = 'present'
               and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid))::int as present,
           (select count(*) from attendance a join servants s on s.id = a.servant_id
             where a.day = days.day and a.status = 'absent'
               and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid))::int as absent,
           (select count(*) from attendance a join servants s on s.id = a.servant_id
             where a.day = days.day and a.status = 'excused'
               and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid))::int as excused,
           (select count(*) from servants s
             where s.is_active and s.role in ('servant', 'branch_admin')
               and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid)
               and (${section}::text is null or coalesce(s.section, 'boys') = ${section}))::int as total
    from days
    order by days.day desc
    limit 120
  `;
}

// ---------- تقرير الفرع ----------

export async function branchReport(sql, branchId) {
  return await sql`
    select b.id as branch_id, b.name as branch_name,
           (select count(*) from places p where p.is_active and p.branch_id = b.id)::int as places,
           (select count(*) from people pe
              join places p on p.id = pe.place_id
             where pe.is_active and p.branch_id = b.id)::int as people,
           (select count(*) from servants s
             where s.is_active and s.role = 'servant' and s.branch_id = b.id)::int as servants,
           (select count(*) from servants s
             where s.is_active and s.role = 'branch_admin' and s.branch_id = b.id)::int as admins,
           coalesce((
             select json_agg(json_build_object(
                      'id', p.id,
                      'address', p.address,
                      'apartment_no', p.apartment_no,
                      'section', coalesce(p.section, 'boys'),
                      'people', (select count(*) from people pe where pe.place_id = p.id and pe.is_active)
                    ) order by p.address)
             from places p
             where p.is_active and p.branch_id = b.id
           ), '[]'::json) as places_detail,
           coalesce((
             select json_agg(json_build_object(
                      'section', x.section,
                      'places', x.places,
                      'people', x.people,
                      'servants', x.servants,
                      'admins', x.admins,
                      'campaigns', x.campaigns
                    ) order by x.section)
             from (
               select sec.section,
                      (select count(*) from places p
                        where p.is_active and p.branch_id = b.id
                          and coalesce(p.section, 'boys') = sec.section)::int as places,
                      (select count(*) from people pe join places p on p.id = pe.place_id
                        where pe.is_active and p.is_active and p.branch_id = b.id
                          and coalesce(p.section, 'boys') = sec.section)::int as people,
                      (select count(*) from servants s2
                        where s2.is_active and s2.branch_id = b.id
                          and s2.role = 'servant'
                          and coalesce(s2.section, 'boys') = sec.section)::int as servants,
                      (select count(*) from servants s3
                        where s3.is_active and s3.branch_id = b.id
                          and s3.role = 'branch_admin'
                          and coalesce(s3.section, 'boys') = sec.section)::int as admins,
                      (select count(*) from campaigns c2
                        where c2.branch_id = b.id
                          and coalesce(c2.section, 'boys') = sec.section)::int as campaigns,
                      (select count(*) from visits v2
                         join campaigns c3 on c3.id = v2.campaign_id
                        where c3.branch_id = b.id
                          and coalesce(c3.section, 'boys') = sec.section)::int as visits
               from (values ('boys'), ('girls')) as sec(section)
             ) x
           ), '[]'::json) as sections_detail
    from branches b
    where (${branchId}::uuid is null or b.id = ${branchId}::uuid)
    order by b.name
  `;
}

// ---------- تفاصيل المكان وموقع المكان ----------

export async function updatePlaceDetails(sql, { placeId, buildingNo, floor, apartmentNo, notes, userId, branchId }) {
  const rows = await sql`
    update places
       set building_no = coalesce(${buildingNo}, building_no),
           floor = coalesce(${floor}, floor),
           apartment_no = coalesce(${apartmentNo}, apartment_no),
           notes = coalesce(${notes}, notes),
           details_updated_by = ${userId}::uuid,
           details_updated_at = now(),
           updated_at = now()
     where id = ${placeId}::uuid
       and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
    returning id, address, building_no, floor, apartment_no, notes, details_updated_at
  `;
  return rows[0] ?? null;
}

// تعديل اسم المكان بس (مفيش أي حاجة تانية بتتغير)
export async function renamePlace(sql, { placeId, address, userId, branchId, section = null }) {
  const rows = await sql`
    update places
       set address = ${address},
           updated_at = now()
     where id = ${placeId}::uuid
       and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
       and (${section}::text is null or coalesce(section, 'boys') = ${section})
    returning id, address
  `;
  return rows[0] ?? null;
}

// اللي هيتمسح مع المكان — عشان التحذير يورّي أرقام حقيقية
export async function placeDeletePreview(sql, { placeId, branchId, section = null }) {
  const rows = await sql`
    select p.id, p.address,
           (select count(*) from people pe where pe.place_id = p.id)::int as people,
           (select count(*) from visits v where v.place_id = p.id)::int as visits,
           (select count(*) from place_servants ps where ps.place_id = p.id)::int as servants
    from places p
    where p.id = ${placeId}::uuid
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
      and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
  `;
  return rows[0] ?? null;
}

// حذف المكان نهائي: المخدومين والزيارات والإسناد وسجل المواقع — كله في جملة واحدة
export async function deletePlace(sql, { placeId, branchId, section = null }) {
  const rows = await sql`
    with target as (
      select p.id from places p
       where p.id = ${placeId}::uuid
         and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
         and (${section}::text is null or coalesce(p.section, 'boys') = ${section})
    ),
    d_visits as (delete from visits where place_id in (select id from target) returning 1),
    d_people as (delete from people where place_id in (select id from target) returning 1),
    d_servants as (delete from place_servants where place_id in (select id from target) returning 1),
    d_place as (delete from places where id in (select id from target) returning id, address)
    select (select count(*) from d_place)::int as deleted,
           (select count(*) from d_people)::int as people,
           (select count(*) from d_visits)::int as visits,
           (select address from d_place limit 1) as address
  `;
  return rows[0] ?? null;
}

export async function addLocationChange(sql, { placeId, lat, lon, accuracy, userId, prevLat, prevLon, prevAccuracy, restored = false }) {
  const rows = await sql`
    insert into place_location_changes (place_id, lat, lon, accuracy_m, prev_lat, prev_lon, prev_accuracy_m, changed_by, restored)
    values (${placeId}::uuid, ${lat}, ${lon}, ${accuracy}, ${prevLat}, ${prevLon}, ${prevAccuracy}, ${userId}::uuid, ${restored})
    returning id, changed_at
  `;
  return rows[0] ?? null;
}

export async function locationHistory(sql, placeId, limit = 10) {
  return await sql`
    select c.id, c.lat, c.lon, c.accuracy_m, c.prev_lat, c.prev_lon, c.prev_accuracy_m,
           c.changed_at, c.restored, s.name as changed_by_name
    from place_location_changes c
    left join servants s on s.id = c.changed_by
    where c.place_id = ${placeId}::uuid
    order by c.changed_at desc
    limit ${Math.min(Number(limit) || 10, 50)}
  `;
}

export async function locationChangeById(sql, placeId, id) {
  const rows = await sql`
    select id, lat, lon, accuracy_m, changed_at
    from place_location_changes
    where place_id = ${placeId}::uuid
      and id = ${id}::uuid
    limit 1
  `;
  return rows[0] ?? null;
}

export async function lastLocationChange(sql, placeId) {
  const rows = await sql`
    select lat, lon, accuracy_m, prev_lat, prev_lon, prev_accuracy_m, changed_at
    from place_location_changes
    where place_id = ${placeId}::uuid
    order by changed_at desc
    limit 1
  `;
  return rows[0] ?? null;
}

export async function personWithPlace(sql, personId) {
  const rows = await sql`
    select pe.id, pe.name, pe.phone, pe.college, pe.study_year, pe.town, pe.relation,
           pe.country, pe.father_of_confession, pe.birth_date, pe.is_active,
           pe.place_id, p.branch_id, p.address, p.floor, p.apartment_no
    from people pe join places p on p.id = pe.place_id
    where pe.id = ${personId}::uuid and pe.is_active
    limit 1
  `;
  return rows[0] ?? null;
}

export async function personVisits(sql, personId) {
  return await sql`
    select v.id, v.visited_at, v.notes, c.name as campaign_name
    from visit_people vp
    join visits v on v.id = vp.visit_id
    left join campaigns c on c.id = v.campaign_id
    where vp.person_id = ${personId}::uuid
    order by v.visited_at desc
    limit 20
  `;
}

export async function updatePerson(sql, { id, name, phone, college, studyYear, town }) {
  const rows = await sql`
    update people set
      name = coalesce(${name}, name),
      phone = coalesce(${phone}, phone),
      college = coalesce(${college}, college),
      study_year = coalesce(${studyYear}, study_year),
      town = coalesce(${town}, town)
    where id = ${id}::uuid and is_active
    returning id, name, phone, college, study_year, town
  `;
  return rows[0] ?? null;
}

export async function deactivatePerson(sql, id) {
  const rows = await sql`
    update people set is_active = false
    where id = ${id}::uuid and is_active
    returning id
  `;
  return rows[0] ?? null;
}


// ---------- حذف فرع نهائي (المالك بس) ----------

export async function branchDeletePreview(sql, branchId) {
  const rows = await sql`
    select b.id, b.name,
           (select count(*) from places p where p.branch_id = b.id)::int as places,
           (select count(*) from people pe join places p on p.id = pe.place_id
             where p.branch_id = b.id)::int as people,
           (select count(*) from visits v join places p on p.id = v.place_id
             where p.branch_id = b.id)::int as visits,
           (select count(*) from attendance a join servants s on s.id = a.servant_id
             where s.branch_id = b.id)::int as attendance,
           (select count(*) from campaigns c where c.branch_id = b.id)::int as campaigns,
           (select count(*) from servants s
             where s.branch_id = b.id and s.role <> 'owner')::int as accounts,
           (select count(*) from servants s
             where s.branch_id = b.id and s.role = 'owner')::int as owners
    from branches b
    where b.id = ${branchId}::uuid
  `;
  return rows[0] ?? null;
}

// الحذف النهائي: حسابات الخدام والأمناء على الفرع بتتمسح،
// وبعدها الفرع نفسه، وكل اللي عليه بيمسح معاه (cascade).
// حساب المالك مايتلمسش: الفرع بيفضل يتحذف وحسابه يبقى من غير فرع.
// ريست الخدمة: اللي هيتمسح دلوقتي — المخدومين، المسؤولين عن الأماكن، الافتقادات، الزيارات
export async function resetPreview(sql) {
  const rows = await sql`
    select (select count(*) from people)::int as people,
           (select count(*) from place_servants)::int as place_servants,
           (select count(*) from campaigns)::int as campaigns,
           (select count(*) from visits)::int as visits,
           (select count(*) from assignments)::int as assignments
  `;
  return rows[0] ?? null;
}

// الريست نفسه: الفروع والخدام والأماكن بتفضل، والمخدومين والإسناد والافتقادات والزيارات بتتمسح
export async function resetServiceData(sql) {
  const rows = await sql`
    with d_visits as (delete from visits returning 1),
         d_assign as (delete from assignments returning 1),
         d_campaigns as (delete from campaigns returning 1),
         d_place_servants as (delete from place_servants returning 1),
         d_people as (delete from people returning 1)
    select (select count(*) from d_people)::int as people,
           (select count(*) from d_place_servants)::int as place_servants,
           (select count(*) from d_campaigns)::int as campaigns,
           (select count(*) from d_visits)::int as visits,
           (select count(*) from d_assign)::int as assignments
  `;
  return rows[0] ?? null;
}

export async function deleteBranch(sql, branchId) {
  // الحسابات والفرع في معاملة واحدة لو الدريفر بيدعمها (Neon بيدعمها)،
  // وإلا بننفذهم ورا بعض زي ما هما.
  if (typeof sql.transaction === 'function') {
    const results = await sql.transaction([
      sql`delete from servants where branch_id = ${branchId}::uuid and role <> 'owner'`,
      sql`delete from branches where id = ${branchId}::uuid returning id, name`,
    ]);
    const last = results && results[results.length - 1];
    const rows = Array.isArray(last) ? last : (last && last.rows) || [];
    return rows[0] ?? null;
  }
  await sql`delete from servants where branch_id = ${branchId}::uuid and role <> 'owner'`;
  const rows = await sql`delete from branches where id = ${branchId}::uuid returning id, name`;
  return rows[0] ?? null;
}
