// إنشاء فرع + حساب (أمين أو خادم) على داتابيز Neon من غير أي بيانات وهمية.
//
//   cd worker
//   DATABASE_URL="postgresql://..." node scripts/create-account.mjs \
//     --username admin --password "كلمة سر قوية" --name "أمين الخدمة" \
//     --role service_admin --branch "فرع مار مرقس"
//
// role: servant | branch_admin | service_admin | priest
// الحساب بيتعمل بـmust_change_password = true، يعني أول دخول هيطلب تغيير كلمة السر.
import { pbkdf2Sync, randomBytes } from 'node:crypto';
import { neon } from '@neondatabase/serverless';

const args = process.argv.slice(2);
const arg = (name, fallback = '') => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? args[i + 1] : fallback;
};

const username = arg('username');
const password = arg('password');
const name = arg('name', username);
const role = arg('role', 'service_admin');
const branchName = arg('branch', 'الفرع الرئيسي');
const phone = arg('phone', null);

if (!process.env.DATABASE_URL) {
  console.error('DATABASE_URL مش متحدد');
  process.exit(1);
}
if (!username || !password || password.length < 8) {
  console.error('لازم --username و --password (٨ حروف على الأقل)');
  process.exit(1);
}
if (!['servant', 'branch_admin', 'service_admin', 'priest'].includes(role)) {
  console.error('--role لازم يكون servant أو branch_admin أو service_admin أو priest');
  process.exit(1);
}

const iterations = 100000; // الحد الأقصى على Cloudflare Workers
const salt = randomBytes(16).toString('base64url');
const hash = pbkdf2Sync(password, Buffer.from(salt, 'base64url'), iterations, 32, 'sha256').toString('base64url');

const sql = neon(process.env.DATABASE_URL);

const found = await sql`select id from branches where name = ${branchName} limit 1`;
const branchId =
  found[0]?.id ?? (await sql`insert into branches (name) values (${branchName}) returning id`)[0].id;

const rows = await sql`
  insert into servants (branch_id, name, role, username, password_hash, password_salt,
                        password_iterations, must_change_password, phone)
  values (${branchId}::uuid, ${name}, ${role}, ${username}, ${hash}, ${salt}, ${iterations}, true, ${phone})
  on conflict ((lower(username))) do nothing
  returning id, username, role
`;

if (!rows[0]) {
  console.error(`اليوزر "${username}" موجود بالفعل`);
  process.exit(1);
}
console.log(`اتعمل الحساب: ${rows[0].username} (${rows[0].role}) — أول دخول هيطلب تغيير كلمة السر`);
