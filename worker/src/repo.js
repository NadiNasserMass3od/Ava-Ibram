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
    join branches b on b.id = s.branch_id
    where lower(s.username) = lower(${username})
    limit 1
  `;
  return rows[0] ?? null;
}

export async function getServant(sql, id) {
  const rows = await sql`
    select s.id, s.name, s.role, s.branch_id, s.is_active, s.token_version,
           s.must_change_password, s.phone, b.name as branch_name
    from servants s
    join branches b on b.id = s.branch_id
    where s.id = ${id}::uuid
    limit 1
  `;
  return rows[0] ?? null;
}

export async function getServantAuth(sql, id) {
  const rows = await sql`select * from servants where id = ${id}::uuid limit 1`;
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

// الحملات المفتوحة اللي عليها إسناد للخادم ده، وأعداده محسوبة على السيرفر
export async function openCampaignsForServant(sql, servantId, branchId, today) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status,
           (c.ends_on < ${today}::date) as ended,
           (select count(distinct a.place_id) from assignments a
             where a.campaign_id = c.id and a.servant_id = ${servantId}::uuid)::int as places_total,
           (select count(distinct v.place_id) from visits v
             where v.campaign_id = c.id
               and v.place_id in (select a.place_id from assignments a
                                   where a.campaign_id = c.id and a.servant_id = ${servantId}::uuid))::int as places_done
    from campaigns c
    where c.status = 'open'
      and c.branch_id = ${branchId}::uuid
      and exists (select 1 from assignments a where a.campaign_id = c.id and a.servant_id = ${servantId}::uuid)
    order by c.starts_on desc, c.name
  `;
  return rows.map(withProgress);
}

// نفس الحاجة للأمين: كل حملات الفرع (أو كل الفروع لو service_admin)
export async function openCampaignsForAdmin(sql, branchId, today) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status, c.branch_id, b.name as branch_name,
           (c.ends_on < ${today}::date) as ended,
           (select count(distinct a.place_id) from assignments a where a.campaign_id = c.id)::int as places_total,
           (select count(distinct v.place_id) from visits v where v.campaign_id = c.id)::int as places_done,
           (select count(distinct a.servant_id) from assignments a where a.campaign_id = c.id)::int as servants_count
    from campaigns c
    join branches b on b.id = c.branch_id
    where c.status = 'open'
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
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

export async function listPlacesForServant(sql, campaignId, servantId) {
  return await sql`
    select p.id, p.address, p.floor, p.apartment_no,
           (select count(*) from people pp where pp.place_id = p.id and pp.is_active)::int as people_count,
           lv.visited_at,
           (lv.visited_at is not null) as done,
           (select string_agg(distinct s2.name, '، ')
              from assignments a2 join servants s2 on s2.id = a2.servant_id
             where a2.campaign_id = ${campaignId}::uuid
               and a2.place_id = p.id
               and a2.servant_id <> ${servantId}::uuid) as companions
    from assignments a
    join places p on p.id = a.place_id
    left join lateral (
      select max(v.visited_at) as visited_at
      from visits v
      where v.campaign_id = ${campaignId}::uuid and v.place_id = p.id
    ) lv on true
    where a.campaign_id = ${campaignId}::uuid
      and a.servant_id = ${servantId}::uuid
    order by p.address
  `;
}

export async function listPlacesForAdmin(sql, campaignId, branchId) {
  return await sql`
    select p.id, p.address, p.floor, p.apartment_no,
           (select count(*) from people pp where pp.place_id = p.id and pp.is_active)::int as people_count,
           (select string_agg(distinct s2.name, '، ')
              from assignments a2 join servants s2 on s2.id = a2.servant_id
             where a2.campaign_id = ${campaignId}::uuid and a2.place_id = p.id) as servant_name,
           (select max(v.visited_at) from visits v
             where v.campaign_id = ${campaignId}::uuid and v.place_id = p.id) as visited_at
    from places p
    where p.is_active
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
    order by p.address
  `;
}

// بيرجع صف بس لو المكان فعلاً مسند للخادم ده في الحملة دي (أساسي أو معاه). غير كده null.
export async function placeForServant(sql, campaignId, placeId, servantId) {
  const rows = await sql`
    select a.id as assignment_id, a.servant_id, a.is_primary,
           p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.accuracy_m, p.notes,
           c.id as campaign_id, c.name as campaign_name, c.status as campaign_status, c.ends_on as campaign_ends_on,
           (select string_agg(distinct s2.name, '، ')
              from assignments a2 join servants s2 on s2.id = a2.servant_id
             where a2.campaign_id = a.campaign_id
               and a2.place_id = a.place_id
               and a2.servant_id <> a.servant_id) as companions
    from assignments a
    join places p on p.id = a.place_id
    join campaigns c on c.id = a.campaign_id
    where a.campaign_id = ${campaignId}::uuid
      and a.place_id = ${placeId}::uuid
      and a.servant_id = ${servantId}::uuid
    limit 1
  `;
  return rows[0] ?? null;
}

export async function placeForAdmin(sql, campaignId, placeId, branchId) {
  const rows = await sql`
    select a.id as assignment_id, a.servant_id, a.is_primary, a.servant_name,
           p.id, p.address, p.floor, p.apartment_no, p.lat, p.lon, p.accuracy_m, p.notes,
           c.id as campaign_id, c.name as campaign_name, c.status as campaign_status, c.ends_on as campaign_ends_on
    from places p
    join campaigns c on c.id = ${campaignId}::uuid
    left join lateral (
      select a2.id, a2.servant_id, a2.is_primary, s.name as servant_name
      from assignments a2 join servants s on s.id = a2.servant_id
      where a2.campaign_id = c.id and a2.place_id = p.id
      order by a2.is_primary desc, a2.created_at asc
      limit 1
    ) a on true
    where p.id = ${placeId}::uuid
      and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid)
    limit 1
  `;
  return rows[0] ?? null;
}

export async function listPeople(sql, placeId) {
  return await sql`
    select id, name, phone, college, study_year, town
    from people
    where place_id = ${placeId}::uuid and is_active
    order by name
  `;
}

export async function lastVisit(sql, assignmentId) {
  const rows = await sql`
    select v.id, v.visited_at, v.notes,
           coalesce((
             select json_agg(pp.name order by pp.name)
             from visit_people vp join people pp on pp.id = vp.person_id
             where vp.visit_id = v.id
           ), '[]'::json) as present
    from visits v
    where v.assignment_id = ${assignmentId}::uuid
    order by v.visited_at desc
    limit 1
  `;
  return rows[0] ?? null;
}

// client_id بيمنع تكرار الزيارة لو الطلب اتبعت مرتين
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

export async function createCampaign(sql, { branchId, name, startsOn, endsOn, openedBy }) {
  const rows = await sql`
    insert into campaigns (branch_id, name, starts_on, ends_on, status, opened_by)
    values (${branchId}::uuid, ${name}, ${startsOn}::date, ${endsOn}::date, 'open', ${openedBy}::uuid)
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

export async function getCampaign(sql, campaignId, branchId) {
  const rows = await sql`
    select c.id, c.name, c.starts_on, c.ends_on, c.status, c.branch_id
    from campaigns c
    where c.id = ${campaignId}::uuid
      and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid)
    limit 1
  `;
  return rows[0] ?? null;
}

// الإسناد الأساسي: مكان واحد في الحملة ليه خادم أساسي واحد (لو أسندت لغيره بيستبدله).
// الإسناد الثاني: خادم تاني معاه على نفس المكان، بحد أقصى اتنين للمكان.
export async function upsertAssignment(sql, { campaignId, placeId, servantId, assignedBy, branchId, isPrimary = true }) {
  if (isPrimary) {
    const rows = await sql`
      insert into assignments (campaign_id, place_id, servant_id, is_primary, assigned_by)
      select ${campaignId}::uuid, ${placeId}::uuid, ${servantId}::uuid, true, ${assignedBy}::uuid
      where exists (select 1 from places p
                     where p.id = ${placeId}::uuid and p.is_active
                       and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid))
        and exists (select 1 from servants s
                     where s.id = ${servantId}::uuid and s.is_active
                       and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid))
        and exists (select 1 from campaigns c
                     where c.id = ${campaignId}::uuid and c.status = 'open'
                       and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid))
      on conflict (campaign_id, place_id) where is_primary
      do update set servant_id = excluded.servant_id, assigned_by = excluded.assigned_by
      returning id, campaign_id, place_id, servant_id, is_primary
    `;
    return rows[0] ?? null;
  }
  const rows = await sql`
    insert into assignments (campaign_id, place_id, servant_id, is_primary, assigned_by)
    select ${campaignId}::uuid, ${placeId}::uuid, ${servantId}::uuid, false, ${assignedBy}::uuid
    where exists (select 1 from assignments a
                   where a.campaign_id = ${campaignId}::uuid and a.place_id = ${placeId}::uuid and a.is_primary)
      and (select count(*) from assignments a
            where a.campaign_id = ${campaignId}::uuid and a.place_id = ${placeId}::uuid) < 2
      and exists (select 1 from places p
                   where p.id = ${placeId}::uuid and p.is_active
                     and (${branchId}::uuid is null or p.branch_id = ${branchId}::uuid))
      and exists (select 1 from servants s
                   where s.id = ${servantId}::uuid and s.is_active
                     and (${branchId}::uuid is null or s.branch_id = ${branchId}::uuid))
      and exists (select 1 from campaigns c
                   where c.id = ${campaignId}::uuid and c.status = 'open'
                     and (${branchId}::uuid is null or c.branch_id = ${branchId}::uuid))
    on conflict do nothing
    returning id, campaign_id, place_id, servant_id, is_primary
  `;
  return rows[0] ?? null;
}

export async function listServants(sql, branchId) {
  return await sql`
    select id, name, username, role, phone
    from servants
    where is_active
      and role in ('servant', 'branch_admin')
      and (${branchId}::uuid is null or branch_id = ${branchId}::uuid)
    order by name
  `;
}
