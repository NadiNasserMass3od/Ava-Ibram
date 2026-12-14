// بيولّد db/seed.sql: بيانات وهمية (فرع واحد، ٥ شقق، ٢٠ نفر، ٣ حسابات)
// التشغيل: npm run seed
import { pbkdf2Sync } from 'node:crypto';

const ITERATIONS = 100000; // Cloudflare Workers بيرفض أكتر من كده

const toB64url = (buf) => Buffer.from(buf).toString('base64url');
const hash = (password, saltB64) =>
  toB64url(pbkdf2Sync(password, Buffer.from(saltB64, 'base64url'), ITERATIONS, 32, 'sha256'));

const BRANCH = '11111111-1111-4111-8111-111111111111';
const sv = (n) => `22222222-2222-4222-8222-${String(n).padStart(12, '0')}`;
const pl = (n) => `33333333-3333-4333-8333-${String(n).padStart(12, '0')}`;
const pe = (n) => `44444444-4444-4444-8444-${String(n).padStart(12, '0')}`;
const asg = (n) => `66666666-6666-4666-8666-${String(n).padStart(12, '0')}`;
const CAMPAIGN = '55555555-5555-4555-8555-000000000001';

const accounts = [
  { id: sv(1), name: 'أمين الخدمة (تجريبي)', role: 'service_admin', username: 'admin', password: 'Admin@2026', phone: '01000000000', salt: toB64url('admin-demo-salt1') },
  { id: sv(2), name: 'مينا جرجس (تجريبي)', role: 'servant', username: 'mina', password: 'Mina@2026', phone: '01000000002', salt: toB64url('mina-demo-salt01') },
  { id: sv(3), name: 'بيتر سامي (تجريبي)', role: 'servant', username: 'peter', password: 'Peter@2026', phone: '01000000003', salt: toB64url('peter-demo-salt1') },
];

// إحداثيات على ميدان عام في الجيزة (مش عمارة سكنية)
const places = [
  { n: 1, address: 'شقة تجريبية ١ — شارع النموذج', floor: '٢', apt: '٣', lat: 30.03831, lon: 31.20891, servant: 2 },
  { n: 2, address: 'شقة تجريبية ٢ — شارع النموذج', floor: '٣', apt: '٧', lat: 30.03847, lon: 31.20912, servant: 2 },
  { n: 3, address: 'شقة تجريبية ٣ — شارع المثال', floor: '١', apt: '٢', lat: 30.03862, lon: 31.20874, servant: 3 },
  { n: 4, address: 'شقة تجريبية ٤ — شارع المثال', floor: '٤', apt: '١١', lat: 30.03878, lon: 31.20901, servant: 3 },
  { n: 5, address: 'شقة تجريبية ٥ — شارع المثال', floor: '٢', apt: '٦', lat: 30.03895, lon: 31.20925, servant: 3 },
];

const names = [
  'مينا جرجس', 'بيتر سامي', 'كيرلس ماجد', 'دميانة فؤاد',
  'أندرو نبيل', 'مارينا عماد', 'شنودة رأفت', 'يوستينا هاني',
  'بولا إيهاب', 'مريم سمير', 'تادرس ممدوح', 'ناردين أشرف',
  'إبرام فادي', 'هالة منير', 'جرجس شريف', 'فيبي رامي',
  'ماريو صفوت', 'سامح عادل', 'أنطونيوس مجدي', 'سيلين وائل',
];
const colleges = ['هندسة', 'طب', 'صيدلة', 'تجارة', 'آداب', 'علوم', 'حاسبات'];
const years = ['أولى', 'تانية', 'تالتة', 'رابعة'];
const towns = ['الجيزة', 'القاهرة', 'فيصل', 'الهرم', 'إمبابة'];

const people = names.map((name, i) => ({
  n: i + 1,
  name,
  phone: `0100000${String(i + 1).padStart(4, '0')}`,
  college: colleges[i % colleges.length],
  year: years[i % years.length],
  town: towns[i % towns.length],
  place: Math.floor(i / 4) + 1, // ٤ نفر في كل شقة
}));

const q = (s) => (s === null || s === undefined ? 'null' : `'${String(s).replace(/'/g, "''")}'`);

const out = [];
out.push('-- بيانات وهمية للتجربة — مش بيانات ناس حقيقية. اتولّدت بـnpm run seed');
out.push('-- التشغيل: psql "$DATABASE_URL" -f db/seed.sql');
out.push('begin;');
out.push('truncate table visit_people, visits, assignments, campaigns, people, place_servants, places, servants, attendance, branches cascade;');
out.push('');
out.push('insert into branches (id, name, responsible_name, phone) values');
out.push(`  ('${BRANCH}', 'فرع تجريبي — الجيزة', 'أمين تجريبي', '01000000000');`);
out.push('');
out.push('insert into servants (id, branch_id, name, role, username, password_hash, password_salt, password_iterations, must_change_password, phone) values');
out.push(accounts.map((a) => `  ('${a.id}', '${BRANCH}', ${q(a.name)}, '${a.role}', ${q(a.username)}, ${q(hash(a.password, a.salt))}, ${q(a.salt)}, ${ITERATIONS}, false, ${q(a.phone)})`).join(',\n') + ';');
out.push('');
out.push('insert into places (id, branch_id, address, floor, apartment_no, lat, lon, accuracy_m, notes) values');
out.push(places.map((p) => `  ('${pl(p.n)}', '${BRANCH}', ${q(p.address)}, ${q(p.floor)}, ${q(p.apt)}, ${p.lat}, ${p.lon}, 25, 'شقة وهمية للاختبار')`).join(',\n') + ';');
out.push('');
out.push('insert into place_servants (place_id, servant_id, is_primary) values');
out.push(places.map((p) => `  ('${pl(p.n)}', '${sv(p.servant)}', true)`).join(',\n') + ';');
out.push('');
out.push('insert into people (id, place_id, name, phone, college, study_year, town) values');
out.push(people.map((x) => `  ('${pe(x.n)}', '${pl(x.place)}', ${q(x.name)}, ${q(x.phone)}, ${q(x.college)}, ${q(x.year)}, ${q(x.town)})`).join(',\n') + ';');
out.push('');
out.push('insert into campaigns (id, branch_id, name, starts_on, ends_on, status, opened_by) values');
out.push(`  ('${CAMPAIGN}', '${BRANCH}', 'لفة بركة', date '2026-12-14', date '2026-12-28', 'open', '${sv(1)}');`);
out.push('');
out.push('insert into assignments (id, campaign_id, place_id, servant_id, is_primary, assigned_by) values');
out.push(places.map((p, i) => `  ('${asg(i + 1)}', '${CAMPAIGN}', '${pl(p.n)}', '${sv(p.servant)}', true, '${sv(1)}')`).join(',\n') + ';');
out.push('');
out.push('commit;');
out.push('');

console.log(out.join('\n'));
