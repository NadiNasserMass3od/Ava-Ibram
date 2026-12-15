// فحص حساب المالك: بيطبع حقائق عن الحساب (من غير أي سر).
// لو FIX_OWNER_PASSWORD=1 وبصمة كلمة السر مش مطابقة للسر، بيصفّرها للسر تاني
// ويفرض تغييرها أول دخول. الاستخدام:
//   DATABASE_URL=... OWNER_PASSWORD=... FIX_OWNER_PASSWORD=1 node scripts/diagnose-owner.mjs
import { pbkdf2Sync, randomBytes } from 'node:crypto';
import { neon } from '@neondatabase/serverless';
import { cleanDatabaseUrl } from '../src/db.js';

const url = cleanDatabaseUrl(process.env.DATABASE_URL);
const password = process.env.OWNER_PASSWORD || '';
const username = (process.env.OWNER_USERNAME || 'nadi').trim().toLowerCase();
const fix = process.env.FIX_OWNER_PASSWORD === '1';
const iterations = 100000;

if (!url) {
  console.error('DATABASE_URL مش متحدد');
  process.exit(1);
}

const sql = neon(url);

function hashOf(pw, salt, iters) {
  return pbkdf2Sync(pw, Buffer.from(salt, 'base64url'), iters, 32, 'sha256').toString('base64url');
}

const rows = await sql`
  select id, username, role, branch_id, is_active, must_change_password,
         password_iterations, password_hash, password_salt, created_at
    from servants
   where role = 'owner'
   order by created_at
`;
console.log(`صفوف المالك: ${rows.length}`);

const clashes = await sql`
  select username, role from servants where lower(username) in ('nadi', 'owner') order by username
`;
console.log('أي حساب بيوزر nadi/owner: ' + clashes.map((r) => `${r.username}(${r.role})`).join(', '));

let needFix = false;
for (const r of rows) {
  const iters = Math.min(Number(r.password_iterations) || iterations, iterations);
  const matches = password ? hashOf(password, r.password_salt, iters) === r.password_hash : null;
  console.log(
    `- ${r.username} role=${r.role} branch=${r.branch_id ?? 'null'} active=${r.is_active} ` +
      `must_change=${r.must_change_password} iters=${r.password_iterations} ` +
      `hash_len=${String(r.password_hash).length} salt_len=${String(r.password_salt).length} ` +
      `password_matches=${matches}`,
  );
  if (matches === false || r.is_active === false) needFix = true;
}

if (needFix && !fix) {
  console.log('فيه مشكلة — شغّل بـFIX_OWNER_PASSWORD=1 عشان تتصفّر');
  process.exit(0);
}

if (needFix && fix) {
  if (!password || password.length < 8) {
    console.error('محتاج OWNER_PASSWORD عشان التصفير');
    process.exit(1);
  }
  const salt = randomBytes(16).toString('base64url');
  const hash = hashOf(password, salt, iterations);
  await sql`
    update servants
       set password_hash = ${hash}, password_salt = ${salt}, password_iterations = ${iterations},
           must_change_password = true, is_active = true, token_version = token_version + 1
     where role = 'owner'
  `;
  console.log('اتصفّرت كلمة سر المالك من السر، وهيتطلب تغييرها أول دخول');
}
