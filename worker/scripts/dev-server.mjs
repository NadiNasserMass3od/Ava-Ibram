// سيرفر تطوير محلي: بيشغّل نفس كود الـWorker بالظبط، بس على Postgres في الذاكرة (PGlite)
// ومعاه البيانات الوهمية. مفيد لتجربة التطبيق من غير ما تعمل حساب Neon.
// التشغيل: npm run dev:local
import http from 'node:http';
import { readFileSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';
import { handle } from '../src/index.js';

const port = Number(process.env.PORT || 8787);

const db = new PGlite();
await db.exec(readFileSync(new URL('../../db/schema.sql', import.meta.url), 'utf8'));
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
  console.log('حسابات التجربة: admin/Admin@2026 · mina/Mina@2026 · peter/Peter@2026');
});
