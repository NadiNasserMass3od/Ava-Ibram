// اختبارات الحتة الأولى: بتشتغل على PGlite (Postgres حقيقي جوه Node) بنفس SQL بتاع Neon.
// التشغيل: npm test
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';
import { handle } from '../src/index.js';
import { hashPassword, randomSalt } from '../src/auth.js';

const schema = readFileSync(new URL('../../db/schema.sql', import.meta.url), 'utf8');
const seed = readFileSync(new URL('../../db/seed.sql', import.meta.url), 'utf8');

const CAMPAIGN = '55555555-5555-4555-8555-000000000001';
const BRANCH = '11111111-1111-4111-8111-111111111111';
const PLACE = (n) => `33333333-3333-4333-8333-${String(n).padStart(12, '0')}`;
const PERSON = (n) => `44444444-4444-4444-8444-${String(n).padStart(12, '0')}`;
const MINA = '22222222-2222-4222-8222-000000000002';
const PETER = '22222222-2222-4222-8222-000000000003';

// داتابيز واحدة للاختبار كله، وبنرجعها لحالة الـseed قبل كل اختبار
const db = new PGlite();
await db.exec(schema);
// نفس اللي بيحصل على Neon في النشر: السكيما وبعدها كل الترحيلات بالترتيب.
// من غير ده الاختبارات كانت بتشتغل على شكل داتابيز غير اللي في الإنتاج فعلاً.
for (const f of readdirSync(new URL('../../db/migrations/', import.meta.url)).filter((n) => n.endsWith('.sql')).sort()) {
  await db.exec(readFileSync(new URL(`../../db/migrations/${f}`, import.meta.url), 'utf8'));
}

const sql = async (strings, ...values) => {
  const text = strings.reduce((acc, s, i) => acc + s + (i < values.length ? `$${i + 1}` : ''), '');
  const res = await db.query(text, values);
  return res.rows;
};

const env = { TOKEN_SECRET: 'test-secret', ALLOWED_ORIGINS: 'https://app.test' };

const call = async (path, { method = 'GET', token, body, origin, now } = {}) => {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  if (origin) headers.Origin = origin;
  const res = await handle(
    new Request(`https://api.test${path}`, {
      method,
      headers,
      body: body ? JSON.stringify(body) : undefined,
    }),
    env,
    sql,
    now,
  );
  const text = await res.text();
  let parsed = null;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch {
    parsed = null;
  }
  return { status: res.status, body: parsed, text, headers: res.headers };
};

const login = async (username, password) => {
  const res = await call('/api/login', { method: 'POST', body: { username, password } });
  assert.equal(res.status, 200, `login ${username} failed: ${res.text}`);
  return res.body;
};

const api = { db, sql, call, login };

test.beforeEach(async () => {
  await db.exec(seed);
});


test('١. الخادم يشوف أماكنه هو بس، والأعداد محسوبة على السيرفر', async () => {
  const mina = await api.login('mina', 'Mina@2026');

  const home = await api.call('/api/home', { token: mina.token });
  assert.equal(home.status, 200);
  assert.equal(home.body.campaigns.length, 1);
  const c = home.body.campaigns[0];
  assert.equal(c.name, 'لفة بركة');
  assert.equal(c.places_total, 2);
  assert.equal(c.places_done, 0);
  assert.equal(c.places_left, 2);
  assert.equal(c.percent, 0);

  const places = await api.call(`/api/places?campaign_id=${CAMPAIGN}`, { token: mina.token });
  assert.equal(places.status, 200);
  assert.equal(places.body.places.length, 2);
  const ids = places.body.places.map((p) => p.id).sort();
  assert.deepEqual(ids, [PLACE(1), PLACE(2)].sort());
  assert.ok(places.body.places.every((p) => p.people_count === 4));
  assert.ok(places.body.places.every((p) => p.done === false));

  const peter = await api.login('peter', 'Peter@2026');
  const peterPlaces = await api.call(`/api/places?campaign_id=${CAMPAIGN}`, { token: peter.token });
  assert.equal(peterPlaces.body.places.length, 3);
  assert.deepEqual(
    peterPlaces.body.places.map((p) => p.id).sort(),
    [PLACE(3), PLACE(4), PLACE(5)].sort(),
  );
});

test('٢. طلب مكان مش بتاعه بيترفض من غير أي داتا', async () => {
  const mina = await api.login('mina', 'Mina@2026');

  const detail = await api.call(`/api/places/${PLACE(3)}?campaign_id=${CAMPAIGN}`, { token: mina.token });
  assert.equal(detail.status, 404);
  assert.deepEqual(Object.keys(detail.body), ['error']);
  assert.ok(!detail.text.includes('شقة تجريبية ٣'), 'الرد مافيهوش عنوان المكان');
  assert.ok(!detail.text.includes('01000000013'), 'الرد مافيهوش أي رقم نفر');

  const visit = await api.call('/api/visits', {
    method: 'POST',
    token: mina.token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(3), client_id: 'x-1', present_person_ids: [] },
  });
  assert.equal(visit.status, 404);
  assert.deepEqual(Object.keys(visit.body), ['error']);

  const loc = await api.call(`/api/places/${PLACE(3)}/location`, {
    method: 'POST',
    token: mina.token,
    body: { campaign_id: CAMPAIGN, lat: 30.1, lon: 31.2, accuracy_m: 10 },
  });
  assert.equal(loc.status, 404);

  const rows = await api.sql`select count(*)::int as n from visits`;
  assert.equal(rows[0].n, 0, 'مفيش زيارة اتسجلت');
  const untouched = await api.sql`select lat, lon from places where id = ${PLACE(3)}::uuid`;
  assert.equal(untouched[0].lat, 30.03862, 'إحداثيات المكان ماتغيرتش');

  // مفيش توكن خالص
  const noToken = await api.call(`/api/places/${PLACE(1)}?campaign_id=${CAMPAIGN}`);
  assert.equal(noToken.status, 401);

  // توكن متلاعب فيه
  const tampered = await api.call('/api/home', { token: `${mina.token}x` });
  assert.equal(tampered.status, 401);
});

test('٣. حملة مقفولة ماينفعش تتسجل عليها زيارة', async () => {
  const admin = await api.login('admin', 'Admin@2026');
  const mina = await api.login('mina', 'Mina@2026');

  const closed = await api.call(`/api/campaigns/${CAMPAIGN}/close`, { method: 'POST', token: admin.token });
  assert.equal(closed.status, 200);
  assert.equal(closed.body.campaign.status, 'closed');

  const visit = await api.call('/api/visits', {
    method: 'POST',
    token: mina.token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'x-2', present_person_ids: [PERSON(1)] },
  });
  assert.equal(visit.status, 409);
  assert.equal(visit.body.error, 'campaign_closed');

  const rows = await api.sql`select count(*)::int as n from visits`;
  assert.equal(rows[0].n, 0);

  // الخادم كمان مايشوفش الحملة المقفولة في الرئيسية
  const home = await api.call('/api/home', { token: mina.token });
  assert.equal(home.body.campaigns.length, 0);
});

test('٤. تبديل الحساب على نفس الجهاز: التوكن بتاع كل واحد بيفتح داتاه هو بس', async () => {
  const mina = await api.login('mina', 'Mina@2026');
  const peter = await api.login('peter', 'Peter@2026');

  const minaHome = await api.call('/api/home', { token: mina.token });
  const peterHome = await api.call('/api/home', { token: peter.token });
  assert.equal(minaHome.body.user.name, 'مينا جرجس (تجريبي)');
  assert.equal(peterHome.body.user.name, 'بيتر سامي (تجريبي)');
  assert.equal(minaHome.body.campaigns[0].places_total, 2);
  assert.equal(peterHome.body.campaigns[0].places_total, 3);

  // توكن مينا مابيرجعش أي حاجة من شقق بيتر
  for (const n of [3, 4, 5]) {
    const res = await api.call(`/api/places/${PLACE(n)}?campaign_id=${CAMPAIGN}`, { token: mina.token });
    assert.equal(res.status, 404);
    assert.ok(!res.text.includes('بيتر'));
  }

  // تغيير كلمة السر بيبطّل التوكن القديم (يعني الخروج الحقيقي على السيرفر)
  await api.sql`update servants set must_change_password = false where id = ${MINA}::uuid`;
  const changed = await api.call('/api/password', {
    method: 'POST',
    token: mina.token,
    body: { current_password: 'Mina@2026', new_password: 'Mina@2027' },
  });
  assert.equal(changed.status, 200);
  assert.ok(changed.body.token);
  const old = await api.call('/api/home', { token: mina.token });
  assert.equal(old.status, 401, 'التوكن القديم بطّل يشتغل');
  const fresh = await api.call('/api/home', { token: changed.body.token });
  assert.equal(fresh.status, 200);
});

test('٥. الأمين يشوف كل حاجة، يفتح حملة، ويسند', async () => {
  const admin = await api.login('admin', 'Admin@2026');

  const home = await api.call('/api/home', { token: admin.token });
  assert.equal(home.status, 200);
  assert.equal(home.body.campaigns[0].places_total, 5);
  assert.equal(home.body.campaigns[0].servants_count, 2);

  const places = await api.call(`/api/places?campaign_id=${CAMPAIGN}`, { token: admin.token });
  assert.equal(places.body.places.length, 5);
  assert.ok(places.body.places.some((p) => p.servant_name === 'بيتر سامي (تجريبي)'));

  const created = await api.call('/api/campaigns', {
    method: 'POST',
    token: admin.token,
    body: { name: 'افتقاد امتحانات', starts_on: '2026-12-20', ends_on: '2027-01-05', branch_id: BRANCH },
  });
  assert.equal(created.status, 201);
  const newId = created.body.campaign.id;

  const assigned = await api.call('/api/assignments', {
    method: 'POST',
    token: admin.token,
    body: { campaign_id: newId, place_id: PLACE(1), servant_id: PETER },
  });
  assert.equal(assigned.status, 201);

  const peter = await api.login('peter', 'Peter@2026');
  const peterHome = await api.call('/api/home', { token: peter.token });
  assert.equal(peterHome.body.campaigns.length, 2);
  const exam = peterHome.body.campaigns.find((c) => c.id === newId);
  // الإسناد بقى سنوي: بيتر بقى مسؤول عن ٤ أماكن (٣ + الشقة اللي اتسندت له)
  assert.equal(exam.places_total, 4);

  // الخادم مايقدرش يفتح حملة ولا يسند
  const forbidden = await api.call('/api/campaigns', {
    method: 'POST',
    token: peter.token,
    body: { name: 'حملة', starts_on: '2026-12-20', ends_on: '2026-12-21' },
  });
  assert.equal(forbidden.status, 403);
  const forbiddenAssign = await api.call('/api/assignments', {
    method: 'POST',
    token: peter.token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(2), servant_id: PETER },
  });
  assert.equal(forbiddenAssign.status, 403);
});

test('٦. تسجيل الافتقاد: بيتسجل مرة واحدة، والنفر بتاع المكان بس', async () => {
  const mina = await api.login('mina', 'Mina@2026');

  // نفر من شقة تانية اتحط في الطلب — لازم يتشال
  const body = {
    campaign_id: CAMPAIGN,
    place_id: PLACE(1),
    client_id: 'visit-abc',
    notes: 'كانوا كلهم موجودين',
    present_person_ids: [PERSON(1), PERSON(2), PERSON(3), PERSON(4), PERSON(13)],
  };
  const first = await api.call('/api/visits', { method: 'POST', token: mina.token, body });
  assert.equal(first.status, 200);
  assert.equal(first.body.visit.created, true);

  const again = await api.call('/api/visits', { method: 'POST', token: mina.token, body });
  assert.equal(again.status, 200);
  assert.equal(again.body.visit.created, false);
  assert.equal(again.body.visit.id, first.body.visit.id);

  const counts = await api.sql`
    select (select count(*)::int from visits) as visits,
           (select count(*)::int from visit_people) as present`;
  assert.equal(counts[0].visits, 1, 'الزيارة اتسجلت مرة واحدة بس');
  assert.equal(counts[0].present, 4, 'النفر اللي من بره المكان ماتسجلوش');

  const home = await api.call('/api/home', { token: mina.token });
  assert.equal(home.body.campaigns[0].places_done, 1);
  assert.equal(home.body.campaigns[0].percent, 50);

  const detail = await api.call(`/api/places/${PLACE(1)}?campaign_id=${CAMPAIGN}`, { token: mina.token });
  assert.equal(detail.status, 200);
  assert.equal(detail.body.people.length, 4);
  assert.equal(detail.body.last_visit.present.length, 4);
  assert.equal(detail.body.last_visit.notes, 'كانوا كلهم موجودين');
});

test('٧. كلمة السر المؤقتة: الحساب مايشوفش داتا قبل ما يغيرها', async () => {
  await api.sql`update servants set must_change_password = true where id = ${PETER}::uuid`;

  const peter = await api.login('peter', 'Peter@2026');
  assert.equal(peter.user.must_change_password, true);

  const blocked = await api.call('/api/home', { token: peter.token });
  assert.equal(blocked.status, 403);
  assert.equal(blocked.body.error, 'password_change_required');

  const wrong = await api.call('/api/password', {
    method: 'POST',
    token: peter.token,
    body: { current_password: 'nope', new_password: 'Peter@2027' },
  });
  assert.equal(wrong.status, 401);

  const short = await api.call('/api/password', {
    method: 'POST',
    token: peter.token,
    body: { current_password: 'Peter@2026', new_password: '123' },
  });
  assert.equal(short.status, 400);

  const ok = await api.call('/api/password', {
    method: 'POST',
    token: peter.token,
    body: { current_password: 'Peter@2026', new_password: 'Peter@2027' },
  });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.user.must_change_password, false);

  const home = await api.call('/api/home', { token: ok.body.token });
  assert.equal(home.status, 200);
  assert.equal(home.body.campaigns[0].places_total, 3);

  // تسجيل دخول بكلمة السر القديمة بطّل يشتغل
  const old = await api.call('/api/login', { method: 'POST', body: { username: 'peter', password: 'Peter@2026' } });
  assert.equal(old.status, 401);
});

test('٨. فرع تاني معزول، والـCORS مقفول على الدومين بتاعنا', async () => {
  await api.db.exec(`
    insert into branches (id, name) values ('99999999-9999-4999-8999-999999999999', 'فرع تاني');
    insert into places (id, branch_id, address) values ('88888888-8888-4888-8888-888888888888', '99999999-9999-4999-8999-999999999999', 'شقة في فرع تاني');
    insert into servants (id, branch_id, name, role, username, password_hash, password_salt, must_change_password)
      values ('77777777-7777-4777-8777-777777777777', '11111111-1111-4111-8111-111111111111', 'أمين فرع تجريبي', 'branch_admin', 'branchadmin', 'x', 'y', false)`);

  // حساب بكلمة سر صح لفرعه
  const { hashPassword, randomSalt } = await import('../src/auth.js');
  const salt = randomSalt();
  const hash = await hashPassword('Branch@2026', salt);
  await api.sql`update servants set password_hash = ${hash}, password_salt = ${salt} where username = 'branchadmin'`;
  const ba = await api.login('branchadmin', 'Branch@2026');

  const other = await api.call('/api/places/88888888-8888-4888-8888-888888888888?campaign_id=' + CAMPAIGN, { token: ba.token });
  assert.equal(other.status, 404);

  const servants = await api.call('/api/servants', { token: ba.token });
  assert.equal(servants.status, 200);
  // القايمة دي للإسناد، فبترجّع الخدام بس (أمين الفرع مش مسؤول مكان)
  assert.deepEqual(
    servants.body.servants.map((s) => s.username).sort(),
    ['mina', 'peter'],
    'أمين الفرع مايشوفش خدام بره فرعه، وأمين الفرع نفسه مش في قايمة المسؤولين',
  );

  // والباك إند بيرفض إسناد أمين الفرع لمكان
  const assignBa = await api.call('/api/assignments', {
    method: 'POST',
    token: ba.token,
    body: { place_id: '33333333-3333-4333-8333-000000000001', servant_id: '77777777-7777-4777-8777-777777777777' },
  });
  assert.equal(assignBa.status, 400, 'أمين الفرع مايتسندش لمكان');

  // CORS
  const preflight = await api.call('/api/home', { method: 'OPTIONS', origin: 'https://app.test' });
  assert.equal(preflight.status, 204);
  assert.equal(preflight.headers.get('access-control-allow-origin'), 'https://app.test');

  const evil = await api.call('/api/home', { method: 'OPTIONS', origin: 'https://evil.test' });
  assert.equal(evil.headers.get('access-control-allow-origin'), null);

  const health = await api.call('/api/health');
  assert.equal(health.status, 200);
});

test('٩. الزيارة بتتقفل مع تاريخ نهاية الحملة، والأمين يقدر يمدد', async () => {
  const admin = await login('admin', 'Admin@2026');
  const mina = await login('mina', 'Mina@2026');
  // تاريخ بعد نهاية الحملة (٢٨/١٢/٢٠٢٦)
  const after = new Date('2026-12-30T12:00:00+02:00');

  const home = await call('/api/home', { token: mina.token, now: after });
  assert.equal(home.status, 200);
  assert.equal(home.body.campaigns[0].ended, true);
  assert.equal(home.body.campaigns[0].visits_open, false);

  const blocked = await call('/api/visits', {
    method: 'POST',
    token: mina.token,
    now: after,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'late-1', present_person_ids: [] },
  });
  assert.equal(blocked.status, 409);
  assert.equal(blocked.body.error, 'campaign_ended');
  const rows = await sql`select count(*)::int as n from visits`;
  assert.equal(rows[0].n, 0);

  // مينفعش يمدد لتاريخ قبل النهاية الحالية
  const back = await call(`/api/campaigns/${CAMPAIGN}/extend`, {
    method: 'POST',
    token: admin.token,
    body: { ends_on: '2026-12-20' },
  });
  assert.equal(back.status, 400);

  const extended = await call(`/api/campaigns/${CAMPAIGN}/extend`, {
    method: 'POST',
    token: admin.token,
    body: { ends_on: '2027-01-15' },
  });
  assert.equal(extended.status, 200);
  assert.equal(extended.body.campaign.ends_on, '2027-01-15');

  const ok = await call('/api/visits', {
    method: 'POST',
    token: mina.token,
    now: after,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'late-2', present_person_ids: [] },
  });
  assert.equal(ok.status, 200, 'بعد التمديد الزيارة اتحسبت');

  // الخادم مايقدرش يمدد
  const forbidden = await call(`/api/campaigns/${CAMPAIGN}/extend`, {
    method: 'POST',
    token: mina.token,
    body: { ends_on: '2027-02-01' },
  });
  assert.equal(forbidden.status, 403);
});

test('١٠. خادم تاني مع الأساسي على نفس المكان', async () => {
  const admin = await login('admin', 'Admin@2026');
  const mina = await login('mina', 'Mina@2026');
  const peter = await login('peter', 'Peter@2026');

  // بيتر يبقى مع مينا على شقة ١ (مش أساسي)
  const second = await call('/api/assignments', {
    method: 'POST',
    token: admin.token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), servant_id: PETER, is_primary: false },
  });
  assert.equal(second.status, 201);
  assert.equal(second.body.assignment.is_primary, false);

  // الاتنين شايفين الشقة، والأعداد مش مضاعفة
  const minaHome = await call('/api/home', { token: mina.token });
  assert.equal(minaHome.body.campaigns[0].places_total, 2);
  const peterHome = await call('/api/home', { token: peter.token });
  assert.equal(peterHome.body.campaigns[0].places_total, 4, 'تلات شقق + الشقة المشتركة');

  const peterPlace = await call(`/api/places/${PLACE(1)}?campaign_id=${CAMPAIGN}`, { token: peter.token });
  assert.equal(peterPlace.status, 200);
  assert.ok(peterPlace.body.place.companions.includes('مينا'), 'بيشوف مين معاه');

  // زيارة من بيتر بتتحسب على المكان مرة واحدة، ومينا بيشوفها خلصت
  const visit = await call('/api/visits', {
    method: 'POST',
    token: peter.token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'shared-1', present_person_ids: [] },
  });
  assert.equal(visit.status, 200);
  const peterAfter = await call('/api/home', { token: peter.token });
  assert.equal(peterAfter.body.campaigns[0].places_done, 1, 'زيارة بيتر بتتحسب على بيتر');
  const minaAfter = await call('/api/home', { token: mina.token });
  assert.equal(minaAfter.body.campaigns[0].places_done, 0, 'مينا لسه ما زارهاش بنفسه');
  const adminAfter = await call('/api/home', { token: admin.token });
  assert.equal(adminAfter.body.campaigns[0].places_done, 1, 'الحملة بتعدّ المكان مرة واحدة');

  // المكان ممكن يكون عليه أكتر من خادم — من غير حد أقصى
  const third = await call('/api/assignments', {
    method: 'POST',
    token: admin.token,
    body: { place_id: PLACE(1), servant_id: PETER, is_primary: true },
  });
  assert.equal(third.status, 201, 'الإسناد السنوي بيقبل أكتر من خادم على المكان');
});


async function createOwner() {
  const { hashPassword, randomSalt } = await import('../src/auth.js');
  const salt = randomSalt();
  const hash = await hashPassword('Owner@2026', salt);
  await db.exec(`
    insert into servants (branch_id, name, role, username, password_hash, password_salt,
                          password_iterations, must_change_password)
    values (null, 'نادي ناصر مسعود', 'owner', 'owner', '${hash}', '${salt}', 100000, false)
  `);
}

test('١١. المالك: ينشئ فرع وأمين خدمة، والأمين يعمل خدامه', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');

  const overview = await call('/api/owner/overview', { token: owner.token });
  assert.equal(overview.status, 200);
  assert.equal(overview.body.overview.branches, 1, 'الفرع التجريبي');
  assert.equal(overview.body.overview.admins, 0);

  const branch = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'فرع مار جرجس', responsible_name: 'أمين تجريبي', phone: '01000000000' },
  });
  assert.equal(branch.status, 201);
  const branchId = branch.body.branch.id;

  const admin = await call(`/api/owner/branches/${branchId}/admin`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين فرع مار جرجس', username: 'amir' },
  });
  assert.equal(admin.status, 201);
  assert.ok(admin.body.temp_password && admin.body.temp_password.length >= 8);

  // الأمين الجديد بيدخل بكلمة السر المؤقتة، ولازم يغيرها
  const firstLogin = await login('amir', admin.body.temp_password);
  assert.equal(firstLogin.user.must_change_password, true);
  const blocked = await call('/api/admin/servants', { token: firstLogin.token });
  assert.equal(blocked.status, 403);
  const changed = await call('/api/password', {
    method: 'POST',
    token: firstLogin.token,
    body: { current_password: admin.body.temp_password, new_password: 'Amir@2027' },
  });
  assert.equal(changed.status, 200);
  const amirToken = changed.body.token;

  // الأمين بيعمل خادم في فرعه
  const servant = await call('/api/admin/servants', {
    method: 'POST',
    token: amirToken,
    body: { name: 'خادم جديد', username: 'newservant' },
  });
  assert.equal(servant.status, 201);
  assert.ok(servant.body.temp_password);

  const list = await call('/api/admin/servants', { token: amirToken });
  assert.equal(list.status, 200);
  // قايمة الخدام فيها الخدام بس — أمين الفرع مش بيتعرض معاهم
  assert.equal(list.body.servants.length, 1, 'الخادم الجديد بس');
  assert.equal(list.body.servants[0].username, 'newservant');

  // المالك بيشوف الفروع كلها
  const branches = await call('/api/owner/branches', { token: owner.token });
  assert.equal(branches.body.branches.length, 2);
  const withAdmin = branches.body.branches.find((b) => b.id === branchId);
  assert.equal(withAdmin.admin_username, 'amir');

  // الخادم مايشوفش لوحة المالك
  const forbidden = await call('/api/owner/branches', { token: amirToken });
  assert.equal(forbidden.status, 403);
});

test('١٢. الأمين: أماكن ونفر وحضور وسجل زيارات، ومعزول على فرعه', async () => {
  const admin = await login('admin', 'Admin@2026');

  // مكان جديد + نفر جوه
  const place = await call('/api/admin/places', {
    method: 'POST',
    token: admin.token,
    body: { branch_id: BRANCH, address: 'شقة جديدة — شارع الاختبار', floor: '٢', apartment_no: '٩' },
  });
  assert.equal(place.status, 201);
  const placeId = place.body.place.id;

  // إضافة المخدومين من حق الخادم المسؤول عن المكان، مش الأمين
  const adminCannotAdd = await call(`/api/admin/places/${placeId}/people`, {
    method: 'POST',
    token: admin.token,
    body: { name: 'مخدوم جديد' },
  });
  assert.equal(adminCannotAdd.status, 403);

  const mina = await login('mina', 'Mina@2026');
  const assignedToMina = await call(`/api/admin/places/${placeId}/servants`, {
    method: 'POST',
    token: admin.token,
    body: { servant_id: MINA },
  });
  assert.equal(assignedToMina.status, 201);

  const person = await call(`/api/places/${placeId}/people`, {
    method: 'POST',
    token: mina.token,
    body: { name: 'مخدوم جديد', phone: '01000000099' },
  });
  assert.equal(person.status, 201);

  const places = await call('/api/admin/places', { token: admin.token });
  assert.equal(places.status, 200);
  const created = places.body.places.find((p) => p.id === placeId);
  assert.equal(created.people, 1);

  // زيارة من مينا، وبعدها السجل عند الأمين
  const visit = await call('/api/visits', {
    method: 'POST',
    token: (await login('mina', 'Mina@2026')).token,
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'log-1', present_person_ids: [PERSON(1), PERSON(2)] },
  });
  assert.equal(visit.status, 200);
  const log = await call('/api/admin/visits', { token: admin.token });
  assert.equal(log.status, 200);
  assert.equal(log.body.visits.length, 1);
  assert.equal(log.body.visits[0].servant_name, 'مينا جرجس (تجريبي)');
  assert.equal(log.body.visits[0].present.length, 2);

  // الحضور
  const day = '2026-12-15';
  const attendance = await call(`/api/admin/attendance?day=${day}`, { token: admin.token });
  assert.equal(attendance.status, 200);
  assert.ok(attendance.body.rows.length >= 2);
  const marked = await call('/api/admin/attendance', {
    method: 'POST',
    token: admin.token,
    body: { servant_id: MINA, day, status: 'present' },
  });
  assert.equal(marked.status, 200);
  const after = await call(`/api/admin/attendance?day=${day}`, { token: admin.token });
  const minaRow = after.body.rows.find((r) => r.servant_id === MINA);
  assert.equal(minaRow.status, 'present');

  // الحملات: إنشاء وقفل
  const created2 = await call('/api/campaigns', {
    method: 'POST',
    token: admin.token,
    body: { name: 'افتقاد تجريبي', starts_on: '2026-12-16', ends_on: '2026-12-20', branch_id: BRANCH },
  });
  assert.equal(created2.status, 201);
  const campaigns = await call('/api/admin/campaigns', { token: admin.token });
  assert.equal(campaigns.body.campaigns.length, 2);

  // أمين فرع تاني مايشوفش حاجة من الفرع ده
  await db.exec(`
    insert into branches (id, name) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'فرع تاني');
    insert into servants (branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password)
    values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'أمين تاني', 'branch_admin', 'otheradmin', 'x', 'y', 100000, false)`);
  const { hashPassword, randomSalt } = await import('../src/auth.js');
  const salt = randomSalt();
  const hash = await hashPassword('Other@2026', salt);
  await db.exec(`update servants set password_hash = '${hash}', password_salt = '${salt}' where username = 'otheradmin'`);
  const other = await login('otheradmin', 'Other@2026');

  const otherPlaces = await call(`/api/admin/places?branch_id=${BRANCH}`, { token: other.token });
  assert.equal(otherPlaces.status, 200);
  assert.equal(otherPlaces.body.places.length, 0, 'أمين الفرع التاني مايشوفش أماكن فرع تاني');

  const otherPlaceDetail = await call(`/api/admin/places/${placeId}/people`, {
    method: 'POST',
    token: other.token,
    body: { name: 'دخيل' },
  });
  assert.equal(otherPlaceDetail.status, 404);

  const otherVisits = await call('/api/admin/visits', { token: other.token });
  assert.equal(otherVisits.body.visits.length, 0);
});

test.after(async () => {
  await db.close();
});

test('١٣. المالك: أكتر من مسؤول للفرع، والشيل من غير ما يتأثر الفرع', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');

  const branch = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'فرع مار مرقس', responsible_name: 'أ. فادي', phone: '01000000001' },
  });
  assert.equal(branch.status, 201);
  const branchId = branch.body.branch.id;

  const first = await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين أول', username: 'admin1' },
  });
  assert.equal(first.status, 201);
  assert.ok(first.body.temp_password, 'كلمة السر المؤقتة بترجع مرة واحدة');

  const second = await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين تاني', username: 'admin2' },
  });
  assert.equal(second.status, 201);

  const list = await call(`/api/owner/branches/${branchId}/admins`, { token: owner.token });
  assert.equal(list.body.admins.length, 2, 'الفرع ليه مسؤولين');

  // الأمين الأول بيعمل مكان على الفرع
  const admin1 = await call('/api/login', {
    method: 'POST',
    body: { username: 'admin1', password: first.body.temp_password },
  });
  assert.equal(admin1.status, 200);
  await call('/api/password', {
    method: 'POST',
    token: admin1.body.token,
    body: { current_password: first.body.temp_password, new_password: 'Admin1@2026' },
  });
  const admin1Login = await login('admin1', 'Admin1@2026');
  const place = await call('/api/admin/places', {
    method: 'POST',
    token: admin1Login.token,
    body: { address: 'شارع الكنيسة ٥' },
  });
  assert.equal(place.status, 201);

  // نشيل الأمين الأول — المكان بيفضل على الفرع
  const removed = await call(`/api/owner/branches/${branchId}/admins/${first.body.admin.id}/remove`, {
    method: 'POST',
    token: owner.token,
  });
  assert.equal(removed.status, 200);
  const after = await call(`/api/owner/branches/${branchId}/admins`, { token: owner.token });
  assert.equal(after.body.admins.length, 1, 'فضل مسؤول واحد');

  const branches = await call('/api/owner/overview', { token: owner.token });
  const row = branches.body.branches.find((b) => b.id === branchId);
  assert.equal(row.places, 1, 'المكان فضل على الفرع بعد شيل المسؤول');
  assert.equal(row.admins_count, 1);

  // الأمين اللي اتشال مايقدرش يدخل تاني
  const blocked = await call('/api/login', {
    method: 'POST',
    body: { username: 'admin1', password: 'Admin1@2026' },
  });
  assert.equal(blocked.status, 401);
});

test('١٤. أيام الحضور: يوم جديد وإحصائياته', async () => {
  const admin = await login('admin', 'Admin@2026');

  const created = await call('/api/admin/attendance/days', {
    method: 'POST',
    token: admin.token,
    body: { day: '2026-12-14', branch_id: BRANCH },
  });
  assert.equal(created.status, 201);

  const marked = await call('/api/admin/attendance', {
    method: 'POST',
    token: admin.token,
    body: { servant_id: MINA, day: '2026-12-14', status: 'present' },
  });
  assert.equal(marked.status, 200);

  const days = await call('/api/admin/attendance/days', { token: admin.token });
  assert.equal(days.status, 200);
  const day = days.body.days.find((d) => String(d.day).startsWith('2026-12-14'));
  assert.ok(day, 'اليوم ظاهر في القايمة');
  assert.equal(day.present, 1);
  assert.equal(day.total, 2, 'مينا وبيتر');

  // الخادم مايشوفش أيام الحضور
  const mina = await login('mina', 'Mina@2026');
  const forbidden = await call('/api/admin/attendance/days', { token: mina.token });
  assert.equal(forbidden.status, 403);
});

test('١٥. تقرير الفرع: أماكن وأفراد وخدام ومسؤولين، وإجمالي الخدمة للمالك', async () => {
  const admin = await login('admin', 'Admin@2026');
  const report = await call('/api/admin/report', { token: admin.token });
  assert.equal(report.status, 200);
  const branch = report.body.branches[0];
  assert.equal(branch.places, 5);
  assert.equal(branch.people, 20);
  assert.equal(branch.servants, 2);
  assert.equal(branch.places_detail.length, 5);
  assert.equal(
    branch.places_detail.reduce((sum, p) => sum + Number(p.people), 0),
    20,
    'مجموع أفراد الأماكن = إجمالي الناس',
  );

  const mina = await login('mina', 'Mina@2026');
  const forbidden = await call('/api/admin/report', { token: mina.token });
  assert.equal(forbidden.status, 403);

  await createOwner();
  const owner = await login('owner', 'Owner@2026');
  const ownerReport = await call('/api/owner/report', { token: owner.token });
  assert.equal(ownerReport.status, 200);
  assert.equal(ownerReport.body.branches.length, 1);
  assert.equal(ownerReport.body.totals.places, 5);
  assert.equal(ownerReport.body.totals.people, 20);
  assert.equal(ownerReport.body.totals.servants, 2);
});

test('١٦. موقع المكان: تأكيد قبل الاستبدال، سجل التغييرات، والرجوع للقديم', async () => {
  const mina = await login('mina', 'Mina@2026');
  const placeId = PLACE(1);

  // المكان في البيانات التجريبية عنده موقع محفوظ، فالحفظ من غير تأكيد بيترفض
  const blocked = await call(`/api/places/${placeId}/location`, {
    method: 'POST',
    token: mina.token,
    body: { lat: 30.04, lon: 31.21, accuracy_m: 30 },
  });
  assert.equal(blocked.status, 409);
  assert.equal(blocked.body.error, 'location_exists');
  assert.equal(blocked.body.next.lat, 30.04);
  const oldLat = blocked.body.current.lat;

  const confirmed = await call(`/api/places/${placeId}/location`, {
    method: 'POST',
    token: mina.token,
    body: { lat: 30.04, lon: 31.21, accuracy_m: 30, confirm: true },
  });
  assert.equal(confirmed.status, 200);
  assert.equal(confirmed.body.previous.lat, oldLat);

  const history = await call(`/api/places/${placeId}/location/history`, { token: mina.token });
  assert.equal(history.status, 200);
  assert.equal(history.body.history.length, 1);
  assert.equal(history.body.history[0].changed_by_name, 'مينا جرجس (تجريبي)');
  assert.ok(history.body.history[0].changed_at);

  const restored = await call(`/api/places/${placeId}/location/restore`, { method: 'POST', token: mina.token });
  assert.equal(restored.status, 200);
  assert.equal(restored.body.lat, oldLat);
  const detail = await call(`/api/places/${placeId}`, { token: mina.token });
  assert.equal(detail.body.place.lat, oldLat);

  const details = await call(`/api/places/${placeId}/details`, {
    method: 'POST',
    token: mina.token,
    body: { building_no: '١٢', floor: '٣', notes: 'جنب الصيدلية' },
  });
  assert.equal(details.status, 200);
  assert.equal(details.body.place.building_no, '١٢');
  assert.equal(details.body.place.notes, 'جنب الصيدلية');

  const peter = await login('peter', 'Peter@2026');
  const notHis = await call(`/api/places/${placeId}/details`, {
    method: 'POST',
    token: peter.token,
    body: { notes: 'محاولة' },
  });
  assert.equal(notHis.status, 404);
});

test('تعديل بياناتي بنفس القيم مش بيرجع تعارض في اسم الدخول', async () => {
  const mina = await login('mina', 'Mina@2026');
  const me = await call('/api/me', { token: mina.token });
  assert.equal(me.status, 200);
  assert.equal(me.body.user.username, 'mina');

  // نفس الاسم ونفس اسم الدخول: مفيش تغيير ومفيش خطأ
  const same = await call('/api/me', {
    method: 'POST',
    token: mina.token,
    body: { name: me.body.user.name, username: me.body.user.username },
  });
  assert.equal(same.status, 200);
  assert.equal(same.body.unchanged, true);
  assert.equal(same.body.user.username, 'mina');

  // تغيير حقيقي لاسم موجود عند حد تاني: 409
  const taken = await call('/api/me', { method: 'POST', token: mina.token, body: { username: 'peter' } });
  assert.equal(taken.status, 409);

  // تغيير التليفون لوحده بيمشي
  const phone = await call('/api/me', { method: 'POST', token: mina.token, body: { phone: '01000000009' } });
  assert.equal(phone.status, 200);
  assert.equal(phone.body.user.phone, '01000000009');
});

test('بياناتي: تاريخ الميلاد وأب الاعتراف والبلد — والحفظ بنفس القيم مش خطأ', async () => {
  const mina = await login('mina', 'Mina@2026');
  const body = { birth_date: '1995-05-04', father_of_confession: 'أبونا مكسيموس', country: 'مصر' };
  const set = await call('/api/me', { method: 'POST', token: mina.token, body });
  assert.equal(set.status, 200);
  assert.equal(set.body.user.country, 'مصر');
  assert.equal(set.body.user.father_of_confession, 'أبونا مكسيموس');
  assert.ok(String(set.body.user.birth_date).startsWith('1995-05-04'));

  const again = await call('/api/me', { method: 'POST', token: mina.token, body });
  assert.equal(again.status, 200);
  assert.equal(again.body.unchanged, true);

  const bad = await call('/api/me', { method: 'POST', token: mina.token, body: { birth_date: '10/11/2001' } });
  assert.equal(bad.status, 400);
});

test('إضافة مخدوم: البلد والكلية والسنة بيتحفظوا، وأب الاعتراف وتاريخ الميلاد والدولة والقرابة مش موجودين', async () => {
  const mina = await login('mina', 'Mina@2026');
  const added = await call(`/api/places/${PLACE(1)}/people`, {
    method: 'POST',
    token: mina.token,
    body: {
      name: 'مخدوم بالبيانات',
      phone: '01000000123',
      town: 'أسيوط',
      birth_date: '2001-11-10',
      country: 'مصر',
      father_of_confession: 'أبونا أنطونيوس',
      relation: 'ابن',
    },
  });
  assert.equal(added.status, 201);
  const detail = await call(`/api/people/${added.body.person.id}`, { token: mina.token });
  assert.equal(detail.status, 200);
  assert.equal(detail.body.person.town, 'أسيوط');
  assert.equal(detail.body.person.can_edit, true);
  assert.equal(detail.body.person.father_of_confession, undefined);
  // البيانات اللي اتشالت مش بترجع خالص
  assert.equal(detail.body.person.birth_date, undefined);
  assert.equal(detail.body.person.country, undefined);
  assert.equal(detail.body.person.relation, undefined);

  // تعديل بنفس القيم مش بيرجع خطأ
  const same = await call(`/api/people/${added.body.person.id}`, {
    method: 'PATCH',
    token: mina.token,
    body: { name: 'مخدوم بالبيانات', town: 'أسيوط' },
  });
  assert.equal(same.status, 200);
  assert.equal(same.body.person.father_of_confession, undefined);
  assert.equal(same.body.person.birth_date, undefined);
  assert.equal(same.body.person.country, undefined);
  assert.equal(same.body.person.relation, undefined);
});

test('أمين الفرع: بيشوف تفاصيل المخدوم بس ما بيعدّلش وما بيحذفش (403)', async () => {
  const admin = await login('admin', 'Admin@2026');
  const mina = await login('mina', 'Mina@2026');
  const added = await call(`/api/places/${PLACE(1)}/people`, {
    method: 'POST',
    token: mina.token,
    body: { name: 'مخدوم للأمين', phone: '01000000777' },
  });
  assert.equal(added.status, 201);
  const id = added.body.person.id;

  // العرض شغال، بس من غير صلاحية تعديل
  const detail = await call(`/api/people/${id}`, { token: admin.token });
  assert.equal(detail.status, 200);
  assert.equal(detail.body.person.can_edit, false);

  const patch = await call(`/api/people/${id}`, {
    method: 'PATCH',
    token: admin.token,
    body: { name: 'الأمين بيحاول' },
  });
  assert.equal(patch.status, 403);

  const del = await call(`/api/people/${id}`, { method: 'DELETE', token: admin.token });
  assert.equal(del.status, 403);

  // الخادم المسؤول بيكمّل عادي
  const ok = await call(`/api/people/${id}`, { method: 'PATCH', token: mina.token, body: { name: 'الخادم عدّل' } });
  assert.equal(ok.status, 200);
  const removed = await call(`/api/people/${id}`, { method: 'DELETE', token: mina.token });
  assert.equal(removed.status, 200);
});

test('بياناتي: الكلية والسنة الدراسية للخادم — وبيترجعوا مع بيانات المستخدم', async () => {
  const mina = await login('mina', 'Mina@2026');
  const set = await call('/api/me', {
    method: 'POST',
    token: mina.token,
    body: { college: 'حاسبات ومعلومات', study_year: 'السنة الثالثة' },
  });
  assert.equal(set.status, 200);
  assert.equal(set.body.user.college, 'حاسبات ومعلومات');
  assert.equal(set.body.user.study_year, 'السنة الثالثة');

  const again = await call('/api/me', {
    method: 'POST',
    token: mina.token,
    body: { college: 'حاسبات ومعلومات', study_year: 'السنة الثالثة' },
  });
  assert.equal(again.status, 200);
  assert.equal(again.body.unchanged, true);

  const me = await call('/api/me', { token: mina.token });
  assert.equal(me.status, 200);
  assert.equal(me.body.user.college, 'حاسبات ومعلومات');
});

test('الأقسام: أمين البنات بيشوف أماكن البنات بس، وأماكنه الجديدة بتتسجل بنات', async () => {
  const admin = await login('admin', 'Admin@2026');
  // مكانين على الفرع، واحد أولاد وواحد بنات (أمين الخدمة بيختار القسم)
  const girls = await call('/api/admin/places', {
    method: 'POST',
    token: admin.token,
    body: { branch_id: BRANCH, address: 'شقة بنات — اختبار', section: 'girls' },
  });
  assert.equal(girls.status, 201);
  assert.equal(girls.body.place.section, 'girls');
  const boys = await call('/api/admin/places', {
    method: 'POST',
    token: admin.token,
    body: { branch_id: BRANCH, address: 'شقة أولاد — اختبار', section: 'boys' },
  });
  assert.equal(boys.status, 201);

  // نخلي الأمين على قسم البنات
  await sql`update servants set role = 'branch_admin', section = 'girls' where username = 'admin'`;

  const list = await call('/api/admin/places', { token: admin.token });
  assert.equal(list.status, 200);
  const addresses = list.body.places.map((p) => p.address);
  assert.ok(addresses.includes('شقة بنات — اختبار'));
  assert.ok(!addresses.includes('شقة أولاد — اختبار'));
  assert.ok(list.body.places.every((p) => p.section === 'girls'));

  // مكان جديد من غير قسم بياخد قسم الأمين
  const auto = await call('/api/admin/places', {
    method: 'POST',
    token: admin.token,
    body: { branch_id: BRANCH, address: 'شقة من غير قسم' },
  });
  assert.equal(auto.status, 201);
  assert.equal(auto.body.place.section, 'girls');
});

test('الأقسام: أمين الأولاد بيشوف الأماكن اللي من غير قسم (بتتحسب أولاد)', async () => {
  const admin = await login('admin', 'Admin@2026');
  await sql`update servants set role = 'branch_admin', section = 'boys' where username = 'admin'`;

  const list = await call('/api/admin/places', { token: admin.token });
  assert.equal(list.status, 200);
  assert.ok(list.body.places.length > 0, 'أمين الأولاد لازم يشوف أماكن فرعه اللي من غير قسم');
  assert.ok(
    list.body.places.every((p) => (p.section ?? 'boys') === 'boys'),
    'مافيش أي مكان بنات في القايمة',
  );

  // ويفتح تفاصيل مكان من غير قسم من غير ما يترفض
  const place = list.body.places[0];
  const detail = await call(`/api/places/${place.id}`, { token: admin.token });
  assert.equal(detail.status, 200);
  assert.equal(detail.body.place.id, place.id);
});

test('الأقسام: تقرير الفرع فيه تفصيل لكل قسم، والمالك بيقدر يفلتر', async () => {
  const admin = await login('admin', 'Admin@2026');
  const girls = await call('/api/admin/places', {
    method: 'POST',
    token: admin.token,
    body: { branch_id: BRANCH, address: 'شقة بنات — تقرير', section: 'girls' },
  });
  assert.equal(girls.status, 201);

  const report = await call('/api/admin/report', { token: admin.token });
  assert.equal(report.status, 200);
  const branch = report.body.branches.find((b) => b.branch_id === BRANCH);
  assert.ok(branch, 'الفرع موجود في التقرير');
  assert.ok(Array.isArray(branch.sections_detail));
  const sections = branch.sections_detail.map((x) => x.section);
  assert.ok(sections.includes('boys'));
  assert.ok(sections.includes('girls'));

  // فلتر قسم واحد
  const girlsOnly = await call(`/api/admin/places?branch_id=${BRANCH}&section=girls`, { token: admin.token });
  assert.equal(girlsOnly.status, 200);
  assert.ok(girlsOnly.body.places.every((p) => p.section === 'girls'));
});

test('حذف الفرع: مالك بس، وبكلمة السر، وبيعدّد اللي هيتمسح قبلها', async () => {
  // حساب مالك للاختبار
  const salt = randomSalt();
  const hash = await hashPassword('Owner@2026', salt);
  await sql`
    insert into servants (name, role, username, password_hash, password_salt, password_iterations, must_change_password)
    values ('نادي ناصر مسعود', 'owner', 'owner', ${hash}, ${salt}, 100000, false)
  `;
  const owner = await login('owner', 'Owner@2026');
  const admin = await login('admin', 'Admin@2026');

  // فرع جديد بحاجة عليه
  const branch = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'فرع للحذف' },
  });
  assert.equal(branch.status, 201);
  const branchId = branch.body.branch.id;

  const place = await call('/api/admin/places', {
    method: 'POST',
    token: owner.token,
    body: { branch_id: branchId, address: 'شقة على الفرع المحذوف' },
  });
  assert.equal(place.status, 201);
  const person = await call(`/api/places/${place.body.place.id}/people`, {
    method: 'POST',
    token: admin.token,
    body: { name: 'مخدوم على الفرع' },
  });
  // الخادم مش مسؤول عن المكان ده، فالمفروض يترفض — بنحط المخدوم بـSQL مباشرة
  assert.ok(person.status === 403 || person.status === 201);
  await sql`insert into people (place_id, name) values (${place.body.place.id}::uuid, 'مخدوم للاختبار')`;

  const created = await call('/api/admin/servants', {
    method: 'POST',
    token: owner.token,
    body: { branch_id: branchId, name: 'خادم على الفرع', username: 'delbranch' },
  });
  assert.equal(created.status, 201);

  const preview = await call(`/api/owner/branches/${branchId}/delete-preview`, { token: owner.token });
  assert.equal(preview.status, 200);
  assert.equal(preview.body.preview.places, 1);
  assert.ok(preview.body.preview.people >= 1);
  assert.equal(preview.body.preview.accounts, 1);

  // مش المالك ممنوع
  const byAdmin = await call(`/api/owner/branches/${branchId}`, {
    method: 'DELETE',
    token: admin.token,
    body: { password: 'Admin@2026' },
  });
  assert.equal(byAdmin.status, 403);

  // كلمة سر غلط
  const badPass = await call(`/api/owner/branches/${branchId}`, {
    method: 'DELETE',
    token: owner.token,
    body: { password: 'غلط خالص' },
  });
  assert.equal(badPass.status, 401);
  const stillThere = await call('/api/owner/branches', { token: owner.token });
  assert.ok(stillThere.body.branches.some((b) => b.id === branchId));

  // الحذف الصح
  const deleted = await call(`/api/owner/branches/${branchId}`, {
    method: 'DELETE',
    token: owner.token,
    body: { password: 'Owner@2026' },
  });
  assert.equal(deleted.status, 200);
  assert.equal(deleted.body.deleted, true);

  const after = await call('/api/owner/branches', { token: owner.token });
  assert.ok(!after.body.branches.some((b) => b.id === branchId));

  // حساب الخادم اللي على الفرع اتمسح، وحساب المالك لسه شغال
  const accounts = await sql`select username from servants where username = 'delbranch'`;
  assert.equal(accounts.length, 0);
  const me = await call('/api/me', { token: owner.token });
  assert.equal(me.status, 200);
});

test('الافتقاد: تعديل الاسم والتواريخ، وحذف نهائي بيعدّد اللي هيتمسح', async () => {
  const admin = await login('admin', 'Admin@2026');
  const mina = await login('mina', 'Mina@2026');

  // الخادم العادي مايقدرش يعدل ولا يحذف
  const forbidden = await call(`/api/admin/campaigns/${CAMPAIGN}`, {
    method: 'PATCH',
    token: mina.token,
    body: { name: 'خلاص', starts_on: '2026-12-01', ends_on: '2026-12-31' },
  });
  assert.equal(forbidden.status, 403);

  // تعديل الاسم والتواريخ
  const edited = await call(`/api/admin/campaigns/${CAMPAIGN}`, {
    method: 'PATCH',
    token: admin.token,
    body: { name: 'افتقاد ديسمبر المعدّل', starts_on: '2026-12-10', ends_on: '2027-01-20' },
  });
  assert.equal(edited.status, 200, edited.text);
  assert.equal(edited.body.campaign.name, 'افتقاد ديسمبر المعدّل');
  assert.equal(edited.body.campaign.starts_on, '2026-12-10');
  assert.equal(edited.body.campaign.ends_on, '2027-01-20');

  // تواريخ مقلوبة تترفض
  const bad = await call(`/api/admin/campaigns/${CAMPAIGN}`, {
    method: 'PATCH',
    token: admin.token,
    body: { name: 'مقلوب', starts_on: '2027-02-01', ends_on: '2027-01-01' },
  });
  assert.equal(bad.status, 400);

  // اسم فاضي يترفض
  const noName = await call(`/api/admin/campaigns/${CAMPAIGN}`, {
    method: 'PATCH',
    token: admin.token,
    body: { name: '   ', starts_on: '2026-12-10', ends_on: '2027-01-20' },
  });
  assert.equal(noName.status, 400);

  // تسجيل افتقاد عشان يبقى فيه حاجة تتحذف معاه
  const visit = await call('/api/visits', {
    method: 'POST',
    token: mina.token,
    now: new Date('2026-12-20T10:00:00Z'),
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'del-campaign-1', present_person_ids: [PERSON(1)] },
  });
  assert.equal(visit.status, 200, visit.text);

  const preview = await call(`/api/admin/campaigns/${CAMPAIGN}/delete-preview`, { token: admin.token });
  assert.equal(preview.status, 200);
  assert.ok(preview.body.preview.places >= 1);
  assert.ok(preview.body.preview.visits >= 1);

  const deleted = await call(`/api/admin/campaigns/${CAMPAIGN}`, { method: 'DELETE', token: admin.token });
  assert.equal(deleted.status, 200, deleted.text);
  assert.equal(deleted.body.deleted.deleted, 1);

  const rows = await sql`select count(*)::int as n from campaigns where id = ${CAMPAIGN}::uuid`;
  assert.equal(rows[0].n, 0);
  const leftVisits = await sql`select count(*)::int as n from visits where campaign_id = ${CAMPAIGN}::uuid`;
  assert.equal(leftVisits[0].n, 0);
  const leftAssign = await sql`select count(*)::int as n from assignments where campaign_id = ${CAMPAIGN}::uuid`;
  assert.equal(leftAssign[0].n, 0);
  // المخدومين والأماكن نفسها مش بتتمسح مع الافتقاد
  const places = await sql`select count(*)::int as n from places`;
  assert.ok(places[0].n >= 1);

  // حذف تاني بيرجع 404
  const again = await call(`/api/admin/campaigns/${CAMPAIGN}`, { method: 'DELETE', token: admin.token });
  assert.equal(again.status, 404);
});

test('ريست المالك: بيمسح المخدومين والمسؤولين عن الأماكن والافتقادات والزيارات، وبيسيب الفروع والخدام والأماكن', async () => {
  const salt = randomSalt();
  const hash = await hashPassword('Owner@2026', salt);
  await sql`
    insert into servants (name, role, username, password_hash, password_salt, password_iterations, must_change_password)
    values ('نادي ناصر مسعود', 'owner', 'owner2', ${hash}, ${salt}, 100000, false)
  `;
  const owner = await login('owner2', 'Owner@2026');
  const admin = await login('admin', 'Admin@2026');
  const mina = await login('mina', 'Mina@2026');

  // زيارة عشان يبقى فيه حاجة تتمسح
  const visit = await call('/api/visits', {
    method: 'POST',
    token: mina.token,
    now: new Date('2026-12-16T10:00:00Z'),
    body: { campaign_id: CAMPAIGN, place_id: PLACE(1), client_id: 'reset-1', present_person_ids: [] },
  });
  assert.equal(visit.status, 200, visit.text);

  const before = await sql`
    select (select count(*) from people)::int as people,
           (select count(*) from campaigns)::int as campaigns,
           (select count(*) from visits)::int as visits,
           (select count(*) from servants)::int as servants,
           (select count(*) from places)::int as places,
           (select count(*) from branches)::int as branches
  `;
  assert.ok(before[0].people > 0);

  // الأمين مايقدرش
  const byAdmin = await call('/api/owner/reset', {
    method: 'POST',
    token: admin.token,
    body: { password: 'Admin@2026' },
  });
  assert.equal(byAdmin.status, 403);

  const preview = await call('/api/owner/reset-preview', { token: owner.token });
  assert.equal(preview.status, 200);
  assert.equal(preview.body.preview.people, before[0].people);
  assert.equal(preview.body.preview.campaigns, before[0].campaigns);
  assert.equal(preview.body.preview.visits, before[0].visits);

  // كلمة سر غلط
  const bad = await call('/api/owner/reset', {
    method: 'POST',
    token: owner.token,
    body: { password: 'غلط' },
  });
  assert.equal(bad.status, 401);
  const untouched = await sql`select count(*)::int as n from people`;
  assert.equal(untouched[0].n, before[0].people);

  // الريست الصح
  const done = await call('/api/owner/reset', {
    method: 'POST',
    token: owner.token,
    body: { password: 'Owner@2026' },
  });
  assert.equal(done.status, 200, done.text);
  assert.equal(done.body.removed.people, before[0].people);

  const after = await sql`
    select (select count(*) from people)::int as people,
           (select count(*) from campaigns)::int as campaigns,
           (select count(*) from visits)::int as visits,
           (select count(*) from place_servants)::int as place_servants,
           (select count(*) from assignments)::int as assignments,
           (select count(*) from servants)::int as servants,
           (select count(*) from places)::int as places,
           (select count(*) from branches)::int as branches
  `;
  assert.equal(after[0].people, 0);
  assert.equal(after[0].campaigns, 0);
  assert.equal(after[0].visits, 0);
  assert.equal(after[0].place_servants, 0);
  assert.equal(after[0].assignments, 0);
  // الفروع والخدام والأماكن زي ما هي
  assert.equal(after[0].servants, before[0].servants);
  assert.equal(after[0].places, before[0].places);
  assert.equal(after[0].branches, before[0].branches);

  // الخادم لسه بيدخل عادي
  const stillIn = await call('/api/me', { token: mina.token });
  assert.equal(stillIn.status, 200);
});

test('٢٨. أكتر من مسؤول على نفس الفرع ونفس القسم، واليوزرنيم بيتفضّى بعد الحذف', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');

  const branch = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'أسيوط' },
  });
  assert.equal(branch.status, 201);
  const branchId = branch.body.branch.id;

  const first = await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين أولاد أول', username: 'emad1', section: 'boys' },
  });
  assert.equal(first.status, 201, first.text);

  // التاني نفس الفرع ونفس القسم — قبل كده كان بيرجع 500 من قيد (فرع + قسم)
  const second = await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'عماد زكريا', username: 'emad', section: 'boys' },
  });
  assert.equal(second.status, 201, second.text);

  const list = await call(`/api/owner/branches/${branchId}/admins`, { token: owner.token });
  assert.equal(list.body.admins.length, 2, 'الفرع ليه مسؤولين على نفس القسم');

  // الأمين الجديد بيدخل فعلاً
  const login2 = await call('/api/login', {
    method: 'POST',
    body: { username: 'emad', password: second.body.temp_password },
  });
  assert.equal(login2.status, 200);

  // نشيل الأول — اليوزرنيم بتاعه يتفضّى ويقدر المالك يعمل واحد جديد بيه
  const removed = await call(`/api/owner/branches/${branchId}/admins/${first.body.admin.id}/remove`, {
    method: 'POST',
    token: owner.token,
  });
  assert.equal(removed.status, 200);

  const reuse = await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين أولاد تاني', username: 'emad1', section: 'girls' },
  });
  assert.equal(reuse.status, 201, 'اليوزرنيم رجع متاح بعد الحذف: ' + reuse.text);

  // اللي اتشال مايدخلش تاني، واللي فضل بيدخل
  const blocked = await call('/api/login', {
    method: 'POST',
    body: { username: 'emad1', password: first.body.temp_password },
  });
  assert.equal(blocked.status, 401, 'الحساب القديم اتعطّل');
  const stillIn = await call('/api/login', {
    method: 'POST',
    body: { username: 'emad', password: second.body.temp_password },
  });
  assert.equal(stillIn.status, 200);

  const after = await call(`/api/owner/branches/${branchId}/admins`, { token: owner.token });
  assert.equal(after.body.admins.length, 2, 'الاتنين الجداد موجودين');
  const usernames = after.body.admins.map((a) => a.username).sort();
  assert.deepEqual(usernames, ['emad', 'emad1'], 'اليوزرنيم الجديد أخد مكان القديم');
});

test('٢٩. أرقام لوحة المالك مطابقة لمجموع تفاصيل الأقسام', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');

  const overview = await call('/api/owner/overview', { token: owner.token });
  assert.equal(overview.status, 200);
  assert.ok(overview.body.branches.length >= 1);

  const sum = (sections, key) => sections.reduce((acc, s) => acc + (s[key] ?? 0), 0);
  for (const b of overview.body.branches) {
    const sections = b.sections_detail ?? [];
    assert.equal(sections.length, 2, `${b.name}: قسمين`);
    assert.equal(b.places, sum(sections, 'places'), `${b.name}: الأماكن`);
    assert.equal(b.people, sum(sections, 'people'), `${b.name}: المخدومين`);
    assert.equal(b.servants, sum(sections, 'servants'), `${b.name}: الخدام`);
    assert.equal(b.admins_count, sum(sections, 'admins'), `${b.name}: المسؤولين`);
    assert.equal(b.campaigns, sum(sections, 'campaigns'), `${b.name}: الافتقادات`);
    assert.equal(b.visits, sum(sections, 'visits'), `${b.name}: الزيارات`);
  }
});

test('٣٠. تقرير الفرع: الخدام والمسؤولين مش متداخلين', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');
  const admin = await login('admin', 'Admin@2026');

  // نضيف أمين تاني على قسم الأولاد للفرع التجريبي
  const branch = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'فرع تاني' },
  });
  const branchId = branch.body.branch.id;
  await call(`/api/owner/branches/${branchId}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'أمين إضافي', username: 'extra', section: 'boys' },
  });

  const report = await call('/api/owner/report', { token: owner.token });
  assert.equal(report.status, 200);
  const sum = (sections, key) => sections.reduce((acc, s) => acc + (s[key] ?? 0), 0);
  for (const b of report.body.branches) {
    const sections = b.sections_detail ?? [];
    assert.equal(b.servants, sum(sections, 'servants'), `${b.branch_name}: خدام`);
    assert.equal(b.admins, sum(sections, 'admins'), `${b.branch_name}: مسؤولين`);
    assert.equal(b.people, sum(sections, 'people'), `${b.branch_name}: مخدومين`);
    assert.equal(b.places, sum(sections, 'places'), `${b.branch_name}: أماكن`);
  }

  // أمين الفرع بيشوف قسمه هو بس
  const mine = await call('/api/admin/report', { token: admin.token });
  assert.equal(mine.status, 200);
});

test('٣١. المالك: قايمة كل الحسابات، ومسحها مع الحفاظ على بيانات الخدمة', async () => {
  await createOwner();
  const owner = await login('owner', 'Owner@2026');
  const admin = await login('admin', 'Admin@2026');

  // الأمين مش مالك: ممنوع
  const forbidden = await call('/api/owner/accounts', { token: admin.token });
  assert.equal(forbidden.status, 403);
  const forbiddenPurge = await call('/api/owner/accounts/purge', {
    method: 'POST',
    token: admin.token,
    body: { confirm: 'purge' },
  });
  assert.equal(forbiddenPurge.status, 403);

  const before = await call('/api/owner/accounts', { token: owner.token });
  assert.equal(before.status, 200);
  const others = before.body.accounts.filter((a) => a.role !== 'owner' && a.is_active);
  assert.ok(others.length >= 3, 'في حسابات غير المالك');
  const visitsBefore = before.body.accounts.reduce((n, a) => n + a.visits, 0);
  const placeServantsBefore = before.body.accounts.reduce((n, a) => n + a.place_servants, 0);

  // لازم تأكيد
  const noConfirm = await call('/api/owner/accounts/purge', { method: 'POST', token: owner.token, body: {} });
  assert.equal(noConfirm.status, 400);

  const purged = await call('/api/owner/accounts/purge', {
    method: 'POST',
    token: owner.token,
    body: { confirm: 'purge' },
  });
  assert.equal(purged.status, 200, purged.text);
  assert.equal(purged.body.purged, others.length, 'كل الحسابات ما عدا المالك اتعطّلت');
  assert.deepEqual(purged.body.active_after.map((a) => a.username), ['owner'], 'فضل المالك بس');

  // بيانات الخدمة زي ما هي
  const counts = await sql`
    select (select count(*) from visits)::int as visits,
           (select count(*) from place_servants)::int as place_servants,
           (select count(*) from places)::int as places,
           (select count(*) from people)::int as people
  `;
  assert.equal(counts[0].visits, visitsBefore, 'الزيارات فضلت');
  assert.equal(counts[0].place_servants, placeServantsBefore, 'مسؤوليات الأماكن فضلت');
  assert.ok(counts[0].places > 0 && counts[0].people > 0, 'الأماكن والمخدومين فضلوا');

  // الحسابات القديمة مابتدخلش، واليوزرنيم بقى متاح
  const blocked = await call('/api/login', { method: 'POST', body: { username: 'mina', password: 'Mina@2026' } });
  assert.equal(blocked.status, 401);
  const mineAgain = await call('/api/owner/branches', {
    method: 'POST',
    token: owner.token,
    body: { name: 'فرع جديد' },
  });
  assert.equal(mineAgain.status, 201);
  const newAdmin = await call(`/api/owner/branches/${mineAgain.body.branch.id}/admins`, {
    method: 'POST',
    token: owner.token,
    body: { name: 'مينا جديد', username: 'mina', section: 'boys' },
  });
  assert.equal(newAdmin.status, 201, 'اليوزرنيم القديم رجع متاح: ' + newAdmin.text);

  // المالك لسه بيدخل
  const me = await call('/api/me', { token: owner.token });
  assert.equal(me.status, 200);
});

test('٣٢. الحذف النهائي لكل الحسابات ما عدا nadi (سكربت scripts/delete-accounts.sql)', async () => {
  const { hashPassword: hp, randomSalt: rs } = await import('../src/auth.js');
  const salt = rs();
  const hash = await hp('Owner@2026', salt);
  await db.exec(`
    insert into servants (branch_id, name, role, username, password_hash, password_salt,
                          password_iterations, must_change_password)
    values (null, 'نادي ناصر مسعود', 'owner', 'nadi', '${hash}', '${salt}', 100000, false)
  `);

  // بيانات مربوطة بالحسابات: زيارة، حضور، ومراجع مش cascade
  await db.exec(`
    insert into visits (campaign_id, place_id, servant_id, client_id, visited_at)
    values ('${CAMPAIGN}', '${PLACE(1)}', '${MINA}', 'test-delete-1', now())
    on conflict do nothing;
    insert into attendance (servant_id, day, status)
    values ('${MINA}', '2026-12-15', 'present')
    on conflict do nothing;
    update places set details_updated_by = '${MINA}' where id = '${PLACE(1)}';
    insert into place_location_changes (place_id, lat, lon, changed_by)
    values ('${PLACE(1)}', 27.1, 31.1, '${MINA}');
    update campaigns set opened_by = '${MINA}' where id = '${CAMPAIGN}';
  `);

  const before = await sql`
    select (select count(*) from servants where role <> 'owner')::int as accounts,
           (select count(*) from visits)::int as visits,
           (select count(*) from assignments)::int as assignments,
           (select count(*) from place_servants)::int as place_servants,
           (select count(*) from attendance)::int as attendance,
           (select count(*) from places)::int as places,
           (select count(*) from people)::int as people,
           (select count(*) from branches)::int as branches
  `;
  assert.ok(before[0].accounts >= 3);
  assert.ok(before[0].visits > 0, 'في زيارات قبل الحذف');

  const script = readFileSync(new URL('../../scripts/delete-accounts.sql', import.meta.url), 'utf8');
  await db.exec(script);

  const after = await sql`
    select (select count(*) from servants where role <> 'owner')::int as accounts,
           (select count(*) from servants)::int as all_accounts,
           (select count(*) from visits)::int as visits,
           (select count(*) from assignments)::int as assignments,
           (select count(*) from place_servants)::int as place_servants,
           (select count(*) from attendance)::int as attendance,
           (select count(*) from places)::int as places,
           (select count(*) from people)::int as people,
           (select count(*) from branches)::int as branches,
           (select count(*) from campaigns)::int as campaigns
  `;
  assert.equal(after[0].accounts, 0, 'كل الحسابات ما عدا المالك اتمسحت');
  assert.equal(after[0].all_accounts, 1, 'فضل حساب واحد');
  // اللي بيتمسح مع الحساب
  assert.equal(after[0].visits, 0, 'الزيارات اتمسحت مع الحسابات');
  assert.equal(after[0].assignments, 0);
  assert.equal(after[0].place_servants, 0);
  assert.equal(after[0].attendance, 0);
  // اللي بيفضل
  assert.equal(after[0].places, before[0].places, 'الأماكن فضلت');
  assert.equal(after[0].people, before[0].people, 'المخدومين فضلوا');
  assert.equal(after[0].branches, before[0].branches, 'الفروع فضلت');
  assert.ok(after[0].campaigns > 0, 'الافتقادات فضلت');
  // المراجع اللي مش cascade بتتفضّى مش بتتكسر
  const nulled = await sql`
    select (select count(*) from places where details_updated_by is not null)::int as places_by,
           (select count(*) from place_location_changes where changed_by is not null)::int as changes_by,
           (select count(*) from campaigns where opened_by is not null)::int as campaigns_by
  `;
  assert.equal(nulled[0].places_by, 0);
  assert.equal(nulled[0].changes_by, 0);
  assert.equal(nulled[0].campaigns_by, 0);

  // المالك لسه بيدخل
  const owner = await call('/api/login', { method: 'POST', body: { username: 'nadi', password: 'Owner@2026' } });
  assert.equal(owner.status, 200, owner.text);
  const me = await call('/api/me', { token: owner.body.token });
  assert.equal(me.status, 200);
  assert.equal(me.body.user.role, 'owner');
});

test('٣٣. الباسوردات متخزنة hash + salt (مش plaintext) والافتراضي ١٠٠٬٠٠٠', async () => {
  const { hashPassword } = await import('../src/auth.js');
  const row = (await sql`
    select username, password_hash, password_salt, password_iterations
      from servants where username = 'mina' limit 1
  `)[0];
  assert.ok(row, 'حساب مينا موجود');
  assert.notEqual(row.password_hash, 'Mina@2026', 'الباسورد نفسه مش متخزن');
  assert.ok(!row.password_hash.includes('Mina@2026'));
  assert.equal(row.password_salt.length, 22, 'ملح ١٦ بايت base64url');
  assert.equal(row.password_hash.length, 43, 'مفتاح ٢٥٦-بت base64url');

  // نفس الملح والتكرارات بيدّي نفس الهاش، وأي باسورد تاني بيدّي هاش مختلف
  const again = await hashPassword('Mina@2026', row.password_salt, row.password_iterations);
  assert.equal(again, row.password_hash);
  const wrong = await hashPassword('Mina@2027', row.password_salt, row.password_iterations);
  assert.notEqual(wrong, row.password_hash);

  // الافتراضي في السكيما = الحد اللي الكود بيستخدمه
  const def = (await sql`
    select column_default from information_schema.columns
     where table_name = 'servants' and column_name = 'password_iterations'
  `)[0];
  assert.equal(def.column_default, '100000', 'الافتراضي موحّد على ١٠٠٬٠٠٠');
});
