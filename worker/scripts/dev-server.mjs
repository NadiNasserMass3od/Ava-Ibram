// سيرفر تطوير محلي: بيشغّل نفس كود الـWorker بالظبط، بس على Postgres في الذاكرة (PGlite)
// ومعاه البيانات الوهمية. مفيد لتجربة التطبيق من غير ما تعمل حساب Neon.
// التشغيل: npm run dev:local
import http from 'node:http';
import { readFileSync, readdirSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';
import { handle } from '../src/index.js';

const port = Number(process.env.PORT || 8787);

const db = new PGlite();
await db.exec(readFileSync(new URL('../../db/schema.sql', import.meta.url), 'utf8'));
// نفس ترتيب النشر الحقيقي على Neon: السكيما وبعدها كل الترحيلات (عشان المحلي يطابق الإنتاج)
for (const f of readdirSync(new URL('../../db/migrations/', import.meta.url)).filter((n) => n.endsWith('.sql')).sort()) {
  await db.exec(readFileSync(new URL(`../../db/migrations/${f}`, import.meta.url), 'utf8'));
}
await db.exec(readFileSync(new URL('../../db/seed.sql', import.meta.url), 'utf8'));

// حساب مالك تجريبي محلي، عشان شاشات المالك تتجرّب وتتصوّر (بيانات وهمية بس)
const ownerSalt = 'b3duZXItZGVtby1zYWx0MQ';
const ownerKey = await crypto.subtle.importKey('raw', new TextEncoder().encode('Owner@2026'), 'PBKDF2', false, ['deriveBits']);
const ownerBits = await crypto.subtle.deriveBits({ name: 'PBKDF2', salt: Buffer.from(ownerSalt, 'base64url'), iterations: 100000, hash: 'SHA-256' }, ownerKey, 256);
const ownerHash = Buffer.from(ownerBits).toString('base64url');
await db.query(
  `insert into servants (id, branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password, phone)
   values ($1, null, $2, 'owner', $3, $4, $5, 100000, false, $6)
   on conflict (id) do nothing`,
  ['22222222-2222-4222-8222-000000000009', 'نادي ناصر مسعود (مالك تجريبي)', 'nadi', ownerHash, ownerSalt, '01000000009'],
);

// فرع تجربة تاني (نفس شكل اللي على تليفون صاحب البرنامج) — بيانات وهمية بس
await db.exec(`
insert into branches (id, name, responsible_name, phone) values
  ('11111111-1111-4111-8111-000000000002', 'إدارة أسيوط', 'بستافرو صليب', '01000000012')
  on conflict (id) do nothing;

insert into servants (id, branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password, phone) values
  ('22222222-2222-4222-8222-000000000011', '11111111-1111-4111-8111-000000000002', 'بستافرو صليب', 'branch_admin', 'bestafros', 'pbOVFzWQH84vibsAff7D1nv7C5a9-v4_j0As1ZceirU', 'bWluYS1kZW1vLXNhbHQwMQ', 100000, false, '01000000012'),
  ('22222222-2222-4222-8222-000000000012', '11111111-1111-4111-8111-000000000002', 'نادي ناصر', 'servant', 'nadin', 'pbOVFzWQH84vibsAff7D1nv7C5a9-v4_j0As1ZceirU', 'bWluYS1kZW1vLXNhbHQwMQ', 100000, false, '01279187774')
  on conflict (id) do nothing;

insert into places (id, branch_id, address, floor, apartment_no, lat, lon, accuracy_m, notes) values
  ('33333333-3333-4333-8333-000000000011', '11111111-1111-4111-8111-000000000002', 'المدينة الجامعية', null, null, 27.18090, 31.18370, 16, 'مافيش حد روجعا البلد'),
  ('33333333-3333-4333-8333-000000000012', '11111111-1111-4111-8111-000000000002', 'بيت أنبا أنطونيوس', null, null, 27.18220, 31.18560, 22, null),
  ('33333333-3333-4333-8333-000000000013', '11111111-1111-4111-8111-000000000002', 'بيت طرطا', null, null, 27.18410, 31.18790, 30, null)
  on conflict (id) do nothing;

insert into place_servants (place_id, servant_id, is_primary) values
  ('33333333-3333-4333-8333-000000000011', '22222222-2222-4222-8222-000000000012', true),
  ('33333333-3333-4333-8333-000000000012', '22222222-2222-4222-8222-000000000012', true),
  ('33333333-3333-4333-8333-000000000013', '22222222-2222-4222-8222-000000000012', true)
  on conflict do nothing;

insert into people (id, place_id, name, phone, college, study_year, town) values
  ('44444444-4444-4444-8444-000000000021', '33333333-3333-4333-8333-000000000011', 'فادي هاني', '01275317044', 'هندسة', 'تالتة', 'أسيوط')
  on conflict (id) do nothing;

insert into campaigns (id, branch_id, name, starts_on, ends_on, status) values
  ('55555555-5555-4555-8555-000000000011', '11111111-1111-4111-8111-000000000002', 'افتقاد ديسمبر', '2026-12-15', '2027-01-14', 'open')
  on conflict (id) do nothing;

insert into assignments (id, campaign_id, place_id, servant_id, is_primary) values
  ('66666666-6666-4666-8666-000000000011', '55555555-5555-4555-8555-000000000011', '33333333-3333-4333-8333-000000000011', '22222222-2222-4222-8222-000000000012', true),
  ('66666666-6666-4666-8666-000000000012', '55555555-5555-4555-8555-000000000011', '33333333-3333-4333-8333-000000000012', '22222222-2222-4222-8222-000000000012', true),
  ('66666666-6666-4666-8666-000000000013', '55555555-5555-4555-8555-000000000011', '33333333-3333-4333-8333-000000000013', '22222222-2222-4222-8222-000000000012', true)
  on conflict do nothing;

insert into visits (id, assignment_id, campaign_id, place_id, servant_id, visited_at, notes, client_id) values
  ('77777777-7777-4777-8777-000000000011', '66666666-6666-4666-8666-000000000011', '55555555-5555-4555-8555-000000000011', '33333333-3333-4333-8333-000000000011', '22222222-2222-4222-8222-000000000012', now() - interval '2 hours', 'مافيش حد روجعا البلد', 'seed-visit-1')
  on conflict do nothing;

insert into place_location_changes (id, place_id, lat, lon, accuracy_m, prev_lat, prev_lon, prev_accuracy_m, changed_by, changed_at, restored) values
  ('88888888-8888-4888-8888-000000000011', '33333333-3333-4333-8333-000000000011', 27.18095, 31.18375, 88, 27.18090, 31.18370, 16, '22222222-2222-4222-8222-000000000012', now() - interval '1 day 3 hours', false),
  ('88888888-8888-4888-8888-000000000012', '33333333-3333-4333-8333-000000000011', 27.18090, 31.18370, 16, 27.18095, 31.18375, 88, '22222222-2222-4222-8222-000000000012', now() - interval '1 day 2 hours', true)
  on conflict (id) do nothing;
`);

// قسم البنات + أمناء القسمين — عشان شاشة التقرير تتجرّب لكل قسم لوحده
await db.exec(`
insert into places (id, branch_id, address, floor, apartment_no, lat, lon, accuracy_m, notes, section) values
  ('33333333-3333-4333-8333-000000000021', '11111111-1111-4111-8111-111111111111', 'شقة بنات ١ — شارع النموذج', '٢', '٥', 30.03840, 31.20900, 20, null, 'girls'),
  ('33333333-3333-4333-8333-000000000022', '11111111-1111-4111-8111-111111111111', 'شقة بنات ٢ — شارع المثال', '٣', '٩', 30.03870, 31.20930, 20, null, 'girls')
  on conflict (id) do nothing;

insert into people (id, place_id, name, phone, college, study_year, town) values
  ('44444444-4444-4444-8444-000000000031', '33333333-3333-4333-8333-000000000021', 'مارينا سامح', '01111110001', 'صيدلة', 'تانية', 'أسيوط'),
  ('44444444-4444-4444-8444-000000000032', '33333333-3333-4333-8333-000000000021', 'إيرين مجدي', '01111110002', 'تجارة', 'رابعة', 'أسيوط'),
  ('44444444-4444-4444-8444-000000000033', '33333333-3333-4333-8333-000000000022', 'كيرلس صفوت', '01111110003', 'هندسة', 'أولى', 'أسيوط')
  on conflict (id) do nothing;

insert into servants (id, branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password, phone, section) values
  ('22222222-2222-4222-8222-000000000021', '11111111-1111-4111-8111-111111111111', 'أمين أولاد تجريبي', 'branch_admin', 'omar', 'pbOVFzWQH84vibsAff7D1nv7C5a9-v4_j0As1ZceirU', 'bWluYS1kZW1vLXNhbHQwMQ', 100000, false, '01000000021', 'boys'),
  ('22222222-2222-4222-8222-000000000022', '11111111-1111-4111-8111-111111111111', 'أمينة بنات تجريبية', 'branch_admin', 'mariam', 'pbOVFzWQH84vibsAff7D1nv7C5a9-v4_j0As1ZceirU', 'bWluYS1kZW1vLXNhbHQwMQ', 100000, false, '01000000022', 'girls'),
  ('22222222-2222-4222-8222-000000000023', '11111111-1111-4111-8111-111111111111', 'خدامة بنات تجريبية', 'servant', 'sara', 'pbOVFzWQH84vibsAff7D1nv7C5a9-v4_j0As1ZceirU', 'bWluYS1kZW1vLXNhbHQwMQ', 100000, false, '01000000023', 'girls')
  on conflict (id) do nothing;
`);

const sql = async (strings, ...values) => {
  const text = strings.reduce((acc, s, i) => acc + s + (i < values.length ? `$${i + 1}` : ''), '');
  const res = await db.query(text, values);
  return res.rows;
};

const env = {
  TOKEN_SECRET: process.env.TOKEN_SECRET || 'local-dev-secret',
  ALLOWED_ORIGINS: process.env.ALLOWED_ORIGINS || '*',
};

const server = http.createServer(async (req, res) => {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const hasBody = !['GET', 'HEAD'].includes(req.method || 'GET') && chunks.length > 0;

  // لوج لكل طلب — عشان نقيس عدد الريكوستات في التجربة
  console.log(`REQ ${req.method} ${req.url}`);
  const request = new Request(`http://127.0.0.1:${port}${req.url}`, {
    method: req.method,
    headers: req.headers,
    body: hasBody ? Buffer.concat(chunks) : undefined,
  });

  try {
    const response = await handle(request, env, sql);
    res.writeHead(response.status, Object.fromEntries(response.headers.entries()));
    res.end(Buffer.from(await response.arrayBuffer()));
  } catch (err) {
    res.writeHead(500, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'server_error' }));
  }
});

server.listen(port, '127.0.0.1', () => {
  console.log(`API شغال على http://127.0.0.1:${port}`);
  console.log('حسابات التجربة: admin/Admin@2026 · mina/Mina@2026 · peter/Peter@2026 · omar/Mina@2026 (أمين أولاد) · mariam/Mina@2026 (أمينة بنات)');
});
