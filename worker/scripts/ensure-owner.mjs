// بينشئ حساب المالك لو مش موجود. كلمة السر من متغير البيئة OWNER_PASSWORD
// (بيتحط كـGitHub Secret) — مش بتتطبع في أي لوج.
import { pbkdf2Sync, randomBytes } from 'node:crypto';
import { neon } from '@neondatabase/serverless';
import { cleanDatabaseUrl } from '../src/db.js';

const url = cleanDatabaseUrl(process.env.DATABASE_URL);
const password = process.env.OWNER_PASSWORD;
const username = (process.env.OWNER_USERNAME || 'owner').trim().toLowerCase();
const name = (process.env.OWNER_NAME || 'نادي ناصر مسعود').trim();

if (!url) {
  console.error('DATABASE_URL مش متحدد');
  process.exit(1);
}
if (!password || password.length < 8) {
  console.error('OWNER_PASSWORD مش متحدد أو أقل من ٨ حروف');
  process.exit(1);
}

const sql = neon(url);
const existing = await sql`select username from servants where role = 'owner' limit 1`;
if (existing[0]) {
  console.log(`حساب المالك موجود بالفعل: ${existing[0].username}`);
  process.exit(0);
}

const taken = await sql`select 1 from servants where lower(username) = ${username} limit 1`;
if (taken[0]) {
  console.error(`اليوزر ${username} مستخدم بحساب تاني — غيّر OWNER_USERNAME`);
  process.exit(1);
}

const iterations = 100000;
const salt = randomBytes(16).toString('base64url');
const hash = pbkdf2Sync(password, Buffer.from(salt, 'base64url'), iterations, 32, 'sha256').toString('base64url');

await sql`
  insert into servants (branch_id, name, role, username, password_hash, password_salt,
                        password_iterations, must_change_password)
  values (null, ${name}, 'owner', ${username}, ${hash}, ${salt}, ${iterations}, true)
`;
console.log(`اتعمل حساب المالك: ${username} (${name}) — هيطلب تغيير كلمة السر أول دخول`);
