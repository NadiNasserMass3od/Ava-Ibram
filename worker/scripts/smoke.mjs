// اختبار دخان على داتابيز حقيقية (Neon): بيعمل فرع وحساب ومكان وحملة، بيجرب
// القراءة والكتابة (حفظ موقع + تسجيل زيارة) بالـhandle الحقيقي، وبعدين بينضّف كل حاجة.
//   DATABASE_URL=... TOKEN_SECRET=... node scripts/smoke.mjs
import { pbkdf2Sync, randomBytes } from 'node:crypto';
import { handle } from '../src/index.js';
import { makeSql } from '../src/db.js';

const sql = makeSql(process.env);
const env = { TOKEN_SECRET: process.env.TOKEN_SECRET || 'smoke', ALLOWED_ORIGINS: '*' };
const tag = `smoke-${Date.now()}`;

const hash = (password, salt) => pbkdf2Sync(password, Buffer.from(salt, 'base64url'), 100000, 32, 'sha256').toString('base64url');
const salt = randomBytes(16).toString('base64url');
const passwordHash = hash('Smoke@2026', salt);

const call = async (path, { method = 'GET', token, body } = {}) => {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await handle(new Request(`https://smoke.local${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  }), env, sql);
  const text = await res.text();
  return { status: res.status, text, body: text.slice(0, 300) };
};

let branchId;
try {
  const b = await sql`insert into branches (name) values (${tag}) returning id`;
  branchId = b[0].id;
  const s = await sql`
    insert into servants (branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password)
    values (${branchId}::uuid, 'خادم اختبار', 'servant', ${tag}, ${passwordHash}, ${salt}, 100000, false)
    returning id`;
  const servantId = s[0].id;
  const p = await sql`insert into places (branch_id, address) values (${branchId}::uuid, 'شقة اختبار') returning id`;
  const placeId = p[0].id;
  await sql`insert into people (place_id, name) values (${placeId}::uuid, 'نفر اختبار') returning id`;
  const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Cairo' }).format(new Date());
  const c = await sql`
    insert into campaigns (branch_id, name, starts_on, ends_on, status)
    values (${branchId}::uuid, ${tag}, ${today}::date, (${today}::date + 7), 'open')
    returning id`;
  const campaignId = c[0].id;
  await sql`insert into assignments (campaign_id, place_id, servant_id) values (${campaignId}::uuid, ${placeId}::uuid, ${servantId}::uuid)`;

  const login = await call('/api/login', { method: 'POST', body: { username: tag, password: 'Smoke@2026' } });
  console.log('login:', login.status, login.status === 200 ? 'ok' : login.body);
  const token = login.status === 200 ? JSON.parse(login.text).token : null;

  console.log('GET home:', JSON.stringify(await call('/api/home', { token })));
  console.log('GET place:', JSON.stringify(await call(`/api/places/${placeId}?campaign_id=${campaignId}`, { token })));
  console.log('POST location:', JSON.stringify(await call(`/api/places/${placeId}/location`, {
    method: 'POST', token, body: { campaign_id: campaignId, lat: 30.03, lon: 31.2, accuracy_m: 20 },
  })));
  console.log('POST visit:', JSON.stringify(await call('/api/visits', {
    method: 'POST', token, body: { campaign_id: campaignId, place_id: placeId, client_id: `${tag}-1`, present_person_ids: [], notes: '' },
  })));
} catch (e) {
  console.log('SMOKE ERROR:', e && e.message);
} finally {
  if (branchId) {
    await sql`delete from visits where campaign_id in (select id from campaigns where branch_id = ${branchId}::uuid)`;
    await sql`delete from assignments where campaign_id in (select id from campaigns where branch_id = ${branchId}::uuid)`;
    await sql`delete from campaigns where branch_id = ${branchId}::uuid`;
    await sql`delete from people where place_id in (select id from places where branch_id = ${branchId}::uuid)`;
    await sql`delete from places where branch_id = ${branchId}::uuid`;
    await sql`delete from attendance where servant_id in (select id from servants where branch_id = ${branchId}::uuid)`;
    await sql`delete from servants where branch_id = ${branchId}::uuid`;
    await sql`delete from branches where id = ${branchId}::uuid`;
    console.log('cleaned up');
  }
}
