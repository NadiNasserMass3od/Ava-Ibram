import { makeSql } from './db.js';
import {
  DEFAULT_ITERATIONS,
  MAX_ITERATIONS,
  hashPassword,
  randomSalt,
  signToken,
  timingSafeEqual,
  verifyToken,
} from './auth.js';
import * as repo from './repo.js';

const TOKEN_TTL_SECONDS = 7 * 24 * 60 * 60;
const ADMIN_ROLES = new Set(['service_admin', 'branch_admin']);
const RECORD_ROLES = new Set(['servant', 'branch_admin']);
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// تاريخ النهارده في القاهرة، عشان الحملة تتقفل بتوقيت الخدمة مش بتوقيت السيرفر
function todayInCairo(now) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Cairo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

// التاريخ ممكن يرجع string أو Date حسب الدريفر
function dateOnly(value) {
  if (value == null) return null;
  if (typeof value === 'string') return value.slice(0, 10);
  try {
    return new Date(value).toISOString().slice(0, 10);
  } catch {
    return null;
  }
}

function campaignView(c, today) {
  const endsOn = dateOnly(c.ends_on);
  const ended = endsOn != null && endsOn < today;
  return { ...c, ends_on: endsOn, ended, visits_open: c.status === 'open' && !ended };
}

export default {
  async fetch(request, env) {
    return await handle(request, env, makeSql(env));
  },
};

export async function handle(request, env, sql, now = new Date()) {
  const cors = corsHeaders(request, env);
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });

  let url;
  try {
    url = new URL(request.url);
  } catch {
    return json({ error: 'bad_request' }, 400, cors);
  }
  const path = url.pathname.replace(/\/+$/, '') || '/';

  try {
    if (path === '/api/health') return json({ ok: true }, 200, cors);
    if (path === '/api/login' && request.method === 'POST') return await login(request, env, sql, cors);

    const auth = await authenticate(request, env, sql);
    if (!auth.ok) return json({ error: 'unauthorized' }, 401, cors);
    const user = auth.user;

    // حساب بكلمة سر مؤقتة مايشوفش داتا غير بياناته، لازم يغيرها الأول
    if (user.must_change_password && path !== '/api/me' && path !== '/api/password') {
      return json({ error: 'password_change_required' }, 403, cors);
    }

    if (path === '/api/me' && request.method === 'GET') {
      return json({ user: publicUser(user) }, 200, cors);
    }

    if (path === '/api/me' && request.method === 'POST') {
      return await updateMe(request, sql, user, cors);
    }

    if (path === '/api/password' && request.method === 'POST') {
      return await changePassword(request, env, sql, user, cors);
    }

    if ((path === '/api/home' || path === '/api/campaigns') && request.method === 'GET') {
      const campaigns = await campaignsFor(sql, user, todayInCairo(now), url);
      return json({ user: publicUser(user), campaigns }, 200, cors);
    }

    if (path === '/api/campaigns' && request.method === 'POST') {
      if (!ADMIN_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      return await createCampaign(request, sql, user, cors);
    }

    let m = path.match(/^\/api\/campaigns\/([^/]+)\/extend$/);
    if (m && request.method === 'POST') {
      if (!ADMIN_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      return await extendCampaign(request, sql, user, m[1], todayInCairo(now), cors);
    }

    m = path.match(/^\/api\/campaigns\/([^/]+)\/close$/);
    if (m && request.method === 'POST') {
      if (!ADMIN_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      return await closeCampaign(sql, user, m[1], todayInCairo(now), cors);
    }

    m = path.match(/^\/api\/campaigns\/([^/]+)\/places$/);
    if (m && request.method === 'GET') {
      return await campaignPlaces(sql, user, m[1], todayInCairo(now), cors, url);
    }

    m = path.match(/^\/api\/places\/([^/]+)\/location\/restore$/);
    if (m && request.method === 'POST') return await restoreLocation(request, sql, user, m[1], cors);

    m = path.match(/^\/api\/places\/([^/]+)\/location\/history$/);
    if (m && request.method === 'GET') {
      if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
      const scope = branchScope(user);
      const row =
        user.role === 'servant'
          ? await repo.placeForServant(sql, null, m[1], user.id)
          : await repo.placeForAdmin(sql, null, m[1], scope, sectionScope(user));
      if (!row) return json({ error: 'not_found' }, 404, cors);
      return json({ history: await repo.locationHistory(sql, m[1]) }, 200, cors);
    }

    m = path.match(/^\/api\/places\/([^/]+)\/details$/);
    if (m && request.method === 'POST') return await updateDetails(request, sql, user, m[1], cors);

    m = path.match(/^\/api\/places\/([^/]+)\/people$/);
    if (m && request.method === 'POST') return await addPersonToPlace(request, sql, user, m[1], cors);

    m = path.match(/^\/api\/people\/([^/]+)$/);
    if (m && request.method === 'GET') return await personDetail(sql, user, m[1], cors);
    if (m && request.method === 'PATCH') return await personUpdate(request, sql, user, m[1], cors);
    if (m && request.method === 'DELETE') return await personDelete(sql, user, m[1], cors);

    m = path.match(/^\/api\/places\/([^/]+)\/location$/);
    if (m && request.method === 'POST') {
      return await setLocation(request, sql, user, m[1], cors);
    }

    m = path.match(/^\/api\/places\/([^/]+)$/);
    if (m && request.method === 'GET') {
      return await placeDetail(sql, user, m[1], url, todayInCairo(now), cors);
    }

    if (path === '/api/places' && request.method === 'GET') {
      return await placesList(sql, user, url, todayInCairo(now), cors);
    }

    if (path === '/api/visits' && request.method === 'POST') {
      return await recordVisit(request, sql, user, todayInCairo(now), cors);
    }

    if (path === '/api/assignments' && request.method === 'POST') {
      if (!ADMIN_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      return await assignPlace(request, sql, user, cors);
    }

    if (path === '/api/servants' && request.method === 'GET') {
      if (!ADMIN_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      const servants = await repo.listServants(sql, branchScope(user), targetSection(user, url, null));
      return json({ servants }, 200, cors);
    }

    // ---------- المالك ----------
    if (path === '/api/owner/overview' && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const overview = await repo.ownerOverview(sql);
      const branches = await repo.listBranchesWithStats(sql);
      return json({ overview, branches }, 200, cors);
    }

    // ريست الخدمة: المالك بس، وبكلمة سر المالك — الفروع والخدام والأماكن بتفضل
    if (path === '/api/owner/reset-preview' && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      return json({ preview: await repo.resetPreview(sql) }, 200, cors);
    }

    if (path === '/api/owner/reset' && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const body = await readJson(request);
      const password = typeof body.password === 'string' ? body.password : '';
      if (!password) return json({ error: 'password_required' }, 400, cors);
      const me = await repo.getServantAuth(sql, user.id);
      if (!me) return json({ error: 'unauthorized' }, 401, cors);
      const hash = await hashPassword(
        password,
        me.password_salt,
        Math.min(asInt(me.password_iterations, DEFAULT_ITERATIONS), MAX_ITERATIONS),
      );
      if (!timingSafeEqual(hash, me.password_hash)) return json({ error: 'bad_password' }, 401, cors);
      const removed = await repo.resetServiceData(sql);
      return json({ removed }, 200, cors);
    }

    if (path === '/api/owner/branches' && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      return json({ branches: await repo.listBranchesWithStats(sql) }, 200, cors);
    }

    // أرقام اللي هيتمسح قبل حذف الفرع
    let dm = path.match(/^\/api\/owner\/branches\/([^/]+)\/delete-preview$/);
    if (dm && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      if (!isUuid(dm[1])) return json({ error: 'not_found' }, 404, cors);
      const preview = await repo.branchDeletePreview(sql, dm[1]);
      if (!preview) return json({ error: 'not_found' }, 404, cors);
      return json({ preview }, 200, cors);
    }

    // حذف الفرع نهائي: مالك بس، وبكلمة سر المالك نفسه
    dm = path.match(/^\/api\/owner\/branches\/([^/]+)$/);
    if (dm && request.method === 'DELETE') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      if (!isUuid(dm[1])) return json({ error: 'not_found' }, 404, cors);
      const body = await readJson(request);
      const password = typeof body.password === 'string' ? body.password : '';
      if (!password) return json({ error: 'password_required' }, 400, cors);
      const me = await repo.getServantAuth(sql, user.id);
      if (!me) return json({ error: 'unauthorized' }, 401, cors);
      const hash = await hashPassword(password, me.password_salt, Math.min(asInt(me.password_iterations, DEFAULT_ITERATIONS), MAX_ITERATIONS));
      if (!timingSafeEqual(hash, me.password_hash)) return json({ error: 'bad_password' }, 401, cors);
      const preview = await repo.branchDeletePreview(sql, dm[1]);
      if (!preview) return json({ error: 'not_found' }, 404, cors);
      const deleted = await repo.deleteBranch(sql, dm[1]);
      if (!deleted) return json({ error: 'not_found' }, 404, cors);
      return json({ deleted: true, branch: deleted, removed: preview }, 200, cors);
    }

    if (path === '/api/owner/branches' && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const body = await readJson(request);
      const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
      if (!name) return json({ error: 'missing_name' }, 400, cors);
      const branch = await repo.createBranch(sql, {
        name,
        responsibleName: typeof body.responsible_name === 'string' ? body.responsible_name.trim() : null,
        phone: typeof body.phone === 'string' ? body.phone.trim() : null,
      });
      if (!branch) return json({ error: 'server_error' }, 500, cors);
      return json({ branch }, 201, cors);
    }

    if (path === '/api/owner/accounts' && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const accounts = await repo.listAllAccounts(sql);
      return json(
        {
          accounts,
          totals: {
            all: accounts.length,
            active: accounts.filter((a) => a.is_active).length,
            owners: accounts.filter((a) => a.role === 'owner').length,
          },
        },
        200,
        cors,
      );
    }

    // مسح الحسابات (تعطيل + تفضية يوزرنيم) ما عدا المالك: بيانات الخدمة مابتتمسحش
    if (path === '/api/owner/accounts/purge' && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const body = await readJson(request);
      if (body.confirm !== 'purge') return json({ error: 'confirm_required' }, 400, cors);
      const keep = Array.isArray(body.keep_usernames)
        ? body.keep_usernames.filter((u) => typeof u === 'string')
        : [];
      const before = await repo.listAllAccounts(sql);
      const removed = await repo.purgeAccountsExcept(sql, keep);
      const after = await repo.listAllAccounts(sql);
      return json(
        {
          purged: removed.length,
          purged_accounts: removed,
          active_after: after.filter((a) => a.is_active).map((a) => ({ id: a.id, name: a.name, username: a.username, role: a.role })),
          kept_data: {
            visits: before.reduce((n, a) => n + a.visits, 0),
            assignments: before.reduce((n, a) => n + a.assignments, 0),
            place_servants: before.reduce((n, a) => n + a.place_servants, 0),
            attendance: before.reduce((n, a) => n + a.attendance, 0),
          },
        },
        200,
        cors,
      );
    }

    m = path.match(/^\/api\/owner\/branches\/([^/]+)\/admins$/);
    if (m && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
      const branch = await repo.getBranch(sql, m[1]);
      if (!branch) return json({ error: 'not_found' }, 404, cors);
      return json({ admins: await repo.listBranchAdmins(sql, m[1]) }, 200, cors);
    }
    if (m && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      return await addBranchAdmin(request, sql, m[1], cors);
    }

    m = path.match(/^\/api\/owner\/branches\/([^/]+)\/admins\/([^/]+)\/remove$/);
    if (m && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      if (!isUuid(m[1]) || !isUuid(m[2])) return json({ error: 'not_found' }, 404, cors);
      const removed = await repo.deactivateBranchAdmin(sql, m[1], m[2]);
      if (!removed) return json({ error: 'not_found' }, 404, cors);
      return json({ removed }, 200, cors);
    }

    m = path.match(/^\/api\/owner\/branches\/([^/]+)\/admin\/disable$/);
    if (m && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
      const branch = await repo.getBranch(sql, m[1]);
      if (!branch) return json({ error: 'not_found' }, 404, cors);
      const previous = await repo.activeBranchAdmin(sql, m[1]);
      if (!previous) return json({ error: 'no_admin' }, 400, cors);
      await repo.deactivateBranchAdmins(sql, m[1]);
      return json({ disabled: { id: previous.id, name: previous.name } }, 200, cors);
    }

    m = path.match(/^\/api\/owner\/branches\/([^/]+)\/admin$/);
    if (m && request.method === 'POST') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      return await setBranchAdmin(request, sql, user, m[1], cors);
    }

    // ---------- أمين الفرع / المالك ----------
    if (path === '/api/owner/report' && request.method === 'GET') {
      if (user.role !== 'owner') return json({ error: 'forbidden' }, 403, cors);
      const branches = await repo.branchReport(sql, null);
      return json({ branches, totals: reportTotals(branches) }, 200, cors);
    }

    if (path.startsWith('/api/admin/')) {
      if (!ADMIN_ROLES_ALL.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
      return await adminRoutes(request, sql, user, url, path, cors);
    }

    return json({ error: 'not_found' }, 404, cors);
  } catch (err) {
    console.error('api_error', err && err.message ? err.message : 'unknown');
    return json({ error: 'server_error' }, 500, cors);
  }
}

// ---------- helpers ----------
// تقرير الأمين على قسمه: بناخد سطر القسم من sections_detail ونستبدل بيه إجمالي الفرع
function narrowBranchToSection(branch, section) {
  const sec = (branch.sections_detail ?? []).find((s) => (s.section ?? 'boys') === section) ?? {};
  const places = (branch.places_detail ?? []).filter((p) => (p.section ?? 'boys') === section);
  return {
    ...branch,
    places: sec.places ?? places.length,
    people: sec.people ?? places.reduce((sum, p) => sum + (p.people ?? 0), 0),
    servants: sec.servants ?? 0,
    admins: sec.admins ?? 0,
    places_detail: places,
    sections_detail: [sec],
  };
}


function json(body, status = 200, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...headers },
  });
}

function corsHeaders(request, env) {
  const origin = request.headers.get('Origin') || '';
  const allowed = String(env.ALLOWED_ORIGINS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const allow = allowed.includes('*') ? '*' : allowed.includes(origin) ? origin : '';
  const headers = { Vary: 'Origin' };
  if (allow) {
    headers['Access-Control-Allow-Origin'] = allow;
    headers['Access-Control-Allow-Headers'] = 'Authorization, Content-Type';
    headers['Access-Control-Allow-Methods'] = 'GET, POST, PATCH, DELETE, OPTIONS';
    headers['Access-Control-Max-Age'] = '86400';
  }
  return headers;
}

function publicUser(user) {
  return {
    id: user.id,
    name: user.name,
    username: user.username ?? null,
    role: user.role,
    branch_id: user.branch_id,
    branch_name: user.branch_name,
    phone: user.phone ?? null,
    birth_date: user.birth_date ?? null,
    country: user.country ?? null,
    father_of_confession: user.father_of_confession ?? null,
    college: user.college ?? null,
    study_year: user.study_year ?? null,
    section: user.section ?? null,
    must_change_password: !!user.must_change_password,
  };
}

const ADMIN_ROLES_ALL = new Set(['owner', 'service_admin', 'branch_admin']);

// المالك وأمين الخدمة بيشوفوا كل الفروع (null)، أمين الفرع والخدام على فرعهم
function branchScope(user) {
  if (user.role === 'owner' || user.role === 'service_admin') return null;
  return user.branch_id;
}

// القسم (أولاد/بنات): الأمين والخادم مقفولين على قسمهم،
// والمالك وأمين الخدمة بيشوفوا الكل أو يختاروا قسم بالبرامتر.
const SECTIONS = new Set(['boys', 'girls']);
function sectionScope(user) {
  if (user.role === 'owner' || user.role === 'service_admin') return null;
  return SECTIONS.has(user.section) ? user.section : null;
}

// القسم المطلوب من الطلب: المالك/أمين الخدمة بيختاروا، والباقي على قسمهم
function targetSection(user, url, body) {
  const own = sectionScope(user);
  if (own) return own;
  const raw = (body && body.section) || (url && url.searchParams.get('section')) || null;
  return SECTIONS.has(raw) ? raw : null;
}

// الفرع اللي الطلب بيتنفذ عليه: أمين الفرع مقفول على فرعه، المالك بيختار
function targetBranch(user, url, body) {
  if (user.role === 'branch_admin') return user.branch_id;
  const raw = (body && body.branch_id) || (url && url.searchParams.get('branch_id')) || null;
  return raw && isUuid(raw) ? raw : null;
}

// إجمالي الخدمة من تقارير الفروع
function reportTotals(branches) {
  return (branches || []).reduce(
    (acc, b) => ({
      branches: acc.branches + 1,
      places: acc.places + (b.places || 0),
      people: acc.people + (b.people || 0),
      servants: acc.servants + (b.servants || 0),
      admins: acc.admins + (b.admins || 0),
    }),
    { branches: 0, places: 0, people: 0, servants: 0, admins: 0 },
  );
}

function tempPassword() {
  const alphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
  const bytes = new Uint8Array(10);
  crypto.getRandomValues(bytes);
  let out = '';
  for (const b of bytes) out += alphabet[b % alphabet.length];
  return out;
}


// الدريفر بيرجّع بعض القيم نص أو رقم حسب النوع/الإصدار، فبنطبّعها هنا
function asInt(value, fallback) {
  const n = Number(value);
  return Number.isFinite(n) && n > 0 ? Math.trunc(n) : fallback;
}

function isTrue(value) {
  return value === true || value === 't' || value === 'true' || value === 1 || value === '1';
}

function isUuid(value) {
  return typeof value === 'string' && UUID_RE.test(value);
}

async function readJson(request) {
  try {
    const body = await request.json();
    return body && typeof body === 'object' ? body : {};
  } catch {
    return {};
  }
}

async function authenticate(request, env, sql) {
  const header = request.headers.get('Authorization') || '';
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  if (!match) return { ok: false };
  if (!env.TOKEN_SECRET) return { ok: false };
  const payload = await verifyToken(match[1], env.TOKEN_SECRET);
  if (!payload) return { ok: false };
  const user = await repo.getServant(sql, payload.sub);
  if (!user || !isTrue(user.is_active)) return { ok: false };
  if (asInt(user.token_version, -1) !== asInt(payload.ver, -2)) return { ok: false };
  return { ok: true, user };
}

async function issueToken(env, user) {
  const exp = Math.floor(Date.now() / 1000) + TOKEN_TTL_SECONDS;
  const token = await signToken({ sub: user.id, ver: user.token_version, iat: Math.floor(Date.now() / 1000), exp }, env.TOKEN_SECRET);
  return { token, expires_at: new Date(exp * 1000).toISOString() };
}

// ---------- auth ----------

async function login(request, env, sql, cors) {
  const body = await readJson(request);
  const username = typeof body.username === 'string' ? body.username.trim() : '';
  const password = typeof body.password === 'string' ? body.password : '';
  if (!username || !password) return json({ error: 'invalid_credentials' }, 401, cors);

  const row = await repo.findUserByUsername(sql, username);
  // نفس الرد في كل الحالات عشان مايتعرفش مين موجود ومين لأ
  if (!row || !isTrue(row.is_active)) {
    await hashPassword(password, randomSalt(), 1000); // تأخير بسيط بدل ما نرجع بسرعة
    return json({ error: 'invalid_credentials' }, 401, cors);
  }
  let hash;
  try {
    hash = await hashPassword(password, row.password_salt, Math.min(asInt(row.password_iterations, DEFAULT_ITERATIONS), MAX_ITERATIONS));
  } catch {
    return json({ error: 'invalid_credentials' }, 401, cors);
  }
  if (!timingSafeEqual(hash, row.password_hash)) {
    return json({ error: 'invalid_credentials' }, 401, cors);
  }

  const token = await issueToken(env, row);
  return json({ ...token, user: publicUser(row) }, 200, cors);
}

async function changePassword(request, env, sql, user, cors) {
  const body = await readJson(request);
  const current = typeof body.current_password === 'string' ? body.current_password : '';
  const next = typeof body.new_password === 'string' ? body.new_password : '';
  if (next.length < 8) return json({ error: 'weak_password' }, 400, cors);

  const row = await repo.getServantAuth(sql, user.id);
  if (!row) return json({ error: 'unauthorized' }, 401, cors);
  let hash;
  try {
    hash = await hashPassword(current, row.password_salt, Math.min(asInt(row.password_iterations, DEFAULT_ITERATIONS), MAX_ITERATIONS));
  } catch {
    return json({ error: 'invalid_credentials' }, 401, cors);
  }
  if (!timingSafeEqual(hash, row.password_hash)) return json({ error: 'invalid_credentials' }, 401, cors);

  const salt = randomSalt();
  const newHash = await hashPassword(next, salt, DEFAULT_ITERATIONS);
  const updated = await repo.updatePassword(sql, user.id, newHash, salt, DEFAULT_ITERATIONS);
  if (!updated) return json({ error: 'server_error' }, 500, cors);

  const fresh = await repo.getServant(sql, user.id);
  const token = await issueToken(env, fresh);
  return json({ ...token, user: publicUser(fresh) }, 200, cors);
}

// ---------- data ----------

async function campaignsFor(sql, user, today, url = null) {
  const section = targetSection(user, url, null);
  if (user.role === 'servant') {
    return await repo.openCampaignsForServant(sql, user.id, user.branch_id, today, section);
  }
  return await repo.openCampaignsForAdmin(sql, branchScope(user), today, section);
}

async function campaignPlaces(sql, user, campaignId, today, cors, url = null) {
  if (!isUuid(campaignId)) return json({ error: 'not_found' }, 404, cors);
  const scope = branchScope(user);
  const campaignRow = await repo.getCampaign(sql, campaignId, scope, targetSection(user, url, null));
  if (!campaignRow) return json({ error: 'not_found' }, 404, cors);
  const campaign = campaignView(campaignRow, today);

  if (user.role === 'servant') {
    const places = await repo.listPlacesForServant(sql, campaignId, user.id);
    return json({ campaign, places }, 200, cors);
  }
  const places = await repo.listPlacesForAdmin(sql, campaignId, scope, targetSection(user, url, null));
  return json({ campaign, places }, 200, cors);
}

async function placesList(sql, user, url, today, cors) {
  const campaignId = url.searchParams.get('campaign_id') || '';
  if (campaignId) return await campaignPlaces(sql, user, campaignId, today, cors, url);
  // من غير حملة: الخادم بيشوف أماكنه السنوية، والأمين بيشوف كل أماكن الفرع
  const scope = branchScope(user);
  const section = targetSection(user, url, null);
  const places =
    user.role === 'servant'
      ? await repo.listPlacesForServant(sql, null, user.id)
      : await repo.listPlacesForAdmin(sql, null, scope, section);
  return json({ campaign: null, places }, 200, cors);
}


// ---------- المخدومين: التفاصيل والتعديل والحذف ----------
// الصلاحية: اللي إيده على المكان (الخادم المسؤول أو المسؤولين)، والتحقق هنا في الباك إند.
async function personAccess(sql, user, personId) {
  if (!isUuid(personId)) return null;
  const person = await repo.personWithPlace(sql, personId);
  if (!person) return null;
  const scope = branchScope(user);
  const place =
    user.role === 'servant'
      ? await repo.placeForServant(sql, null, person.place_id, user.id)
      : await repo.placeForAdmin(sql, null, person.place_id, scope, sectionScope(user));
  if (!place) return null;
  return person;
}

async function personDetail(sql, user, personId, cors) {
  const person = await personAccess(sql, user, personId);
  if (!person) return json({ error: 'not_found' }, 404, cors);
  const visits = await repo.personVisits(sql, person.id);
  return json(
    {
      person: {
        id: person.id,
        name: person.name,
        phone: person.phone,
        college: person.college,
        study_year: person.study_year,
        town: person.town,
        // التعديل والحذف من حق الخادم المسؤول عن المكان بس — الأمين بيشوف بس
        can_edit: user.role === 'servant',
        place_id: person.place_id,
        place_address: person.address,
        place_floor: person.floor,
        place_apartment_no: person.apartment_no,
      },
      visits,
    },
    200,
    cors,
  );
}

function cleanText(value, max) {
  if (typeof value !== 'string') return null;
  const text = value.trim();
  if (!text) return null;
  return text.slice(0, max);
}

async function personUpdate(request, sql, user, personId, cors) {
  const person = await personAccess(sql, user, personId);
  if (!person) return json({ error: 'not_found' }, 404, cors);
  // الخادم المسؤول عن المكان بس هو اللي بيعدّل — أمين الفرع عرض فقط
  if (user.role !== 'servant') return json({ error: 'forbidden' }, 403, cors);
  const body = await readJson(request);
  const name = body.name === undefined ? null : cleanText(body.name, 120);
  if (body.name !== undefined && !name) return json({ error: 'missing_name' }, 400, cors);
  const phone = body.phone === undefined ? null : cleanText(body.phone, 30);
  const college = body.college === undefined ? null : cleanText(body.college, 120);
  const town = body.town === undefined ? null : cleanText(body.town, 120);
  const studyYear = body.study_year === undefined || body.study_year === null || body.study_year === ''
    ? null
    : String(body.study_year).trim().slice(0, 30) || null;
  if (phone && !/^[0-9+\s-]{6,20}$/.test(phone)) return json({ error: 'bad_phone' }, 400, cors);
  const row = await repo.updatePerson(sql, {
    id: person.id,
    name,
    phone,
    college,
    studyYear,
    town,
  });
  if (!row) return json({ error: 'not_found' }, 404, cors);
  return json({ person: row }, 200, cors);
}

async function personDelete(sql, user, personId, cors) {
  const person = await personAccess(sql, user, personId);
  if (!person) return json({ error: 'not_found' }, 404, cors);
  // الحذف من حق الخادم المسؤول عن المكان بس
  if (user.role !== 'servant') return json({ error: 'forbidden' }, 403, cors);
  const row = await repo.deactivatePerson(sql, person.id);
  if (!row) return json({ error: 'not_found' }, 404, cors);
  return json({ deleted: { id: row.id } }, 200, cors);
}

async function placeDetail(sql, user, placeId, url, today, cors) {
  const rawCampaign = url.searchParams.get('campaign_id') || '';
  const campaignId = isUuid(rawCampaign) ? rawCampaign : null;
  if (!isUuid(placeId)) return json({ error: 'not_found' }, 404, cors);

  const scope = branchScope(user);
  let row;
  if (user.role === 'servant') {
    row = await repo.placeForServant(sql, campaignId, placeId, user.id);
  } else {
    row = await repo.placeForAdmin(sql, campaignId, placeId, scope, sectionScope(user));
  }
  // 404 من غير أي داتا: المكان اللي مش بتاعه مايتعرفش أصلاً
  if (!row) return json({ error: 'not_found' }, 404, cors);

  const people = await repo.listPeople(sql, placeId);
  const visit = await repo.lastVisit(sql, placeId, campaignId);

  return json(
    {
      campaign: row.campaign_id
        ? campaignView(
            { id: row.campaign_id, name: row.campaign_name, status: row.campaign_status, ends_on: row.campaign_ends_on },
            today,
          )
        : null,
      place: {
        id: row.id,
        address: row.address,
        floor: row.floor,
        apartment_no: row.apartment_no,
        lat: row.lat,
        lon: row.lon,
        accuracy_m: row.accuracy_m,
        notes: row.notes,
        assigned: true,
        servant_name: row.servant_name ?? null,
        companions: row.companions ?? null,
      },
      people,
      last_visit: visit,
    },
    200,
    cors,
  );
}

async function setLocation(request, sql, user, placeId, cors) {
  if (!RECORD_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
  const body = await readJson(request);
  const campaignId = isUuid(body.campaign_id) ? body.campaign_id : null;
  const lat = Number(body.lat);
  const lon = Number(body.lon);
  const accuracy = body.accuracy_m == null ? null : Number(body.accuracy_m);
  if (!isUuid(placeId)) return json({ error: 'not_found' }, 404, cors);
  if (!Number.isFinite(lat) || lat < -90 || lat > 90) return json({ error: 'bad_location' }, 400, cors);
  if (!Number.isFinite(lon) || lon < -180 || lon > 180) return json({ error: 'bad_location' }, 400, cors);

  const scope = branchScope(user);
  const row =
    user.role === 'servant'
      ? await repo.placeForServant(sql, campaignId, placeId, user.id)
      : await repo.placeForAdmin(sql, campaignId, placeId, scope, sectionScope(user));
  if (!row) return json({ error: 'not_found' }, 404, cors);

  const prev = row.lat != null && row.lon != null
    ? { lat: row.lat, lon: row.lon, accuracy_m: row.accuracy_m ?? null }
    : null;

  // لو فيه موقع محفوظ، مش بنستبدله غير بعد تأكيد صريح — عشان دوستين بالغلط مايمسحوش الصح
  if (prev && body.confirm !== true) {
    return json({ error: 'location_exists', current: prev, next: { lat, lon, accuracy_m: Number.isFinite(accuracy) ? accuracy : null } }, 409, cors);
  }

  await repo.addLocationChange(sql, {
    placeId,
    lat,
    lon,
    accuracy: Number.isFinite(accuracy) ? accuracy : null,
    userId: user.id,
    prevLat: prev ? prev.lat : null,
    prevLon: prev ? prev.lon : null,
    prevAccuracy: prev ? prev.accuracy_m : null,
  });
  await repo.savePlaceLocation(sql, placeId, lat, lon, Number.isFinite(accuracy) ? accuracy : null);
  return json({ ok: true, lat, lon, previous: prev }, 200, cors);
}

// الخادم بيعدّل بياناته هو بس: الاسم، اليوزرنيم، التليفون. (كلمة السر لها مسار لوحده)
// تاريخ من الداتابيز (Date أو نص) بصيغة yyyy-MM-dd
function isoDateOnly(value) {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString().slice(0, 10);
  return String(value).slice(0, 10);
}

async function updateMe(request, sql, user, cors) {
  const body = await readJson(request);
  const current = await repo.getServant(sql, user.id);
  if (!current) return json({ error: 'not_found' }, 404, cors);

  // بنقارن كل حقل باللي متسجل بالفعل، وبنبعت للسيرفر اللي اتغيّر بس.
  const fields = {};

  if (body.name !== undefined) {
    const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
    if (!name) return json({ error: 'missing_name' }, 400, cors);
    if (name !== (current.name ?? '')) fields.name = name;
  }
  if (body.phone !== undefined) {
    const phone = typeof body.phone === 'string' ? body.phone.trim().slice(0, 20) : '';
    const next = phone || null;
    if ((current.phone ?? null) !== next) fields.phone = next;
  }
  if (body.birth_date !== undefined) {
    const raw = body.birth_date === null ? '' : String(body.birth_date).trim().slice(0, 10);
    if (raw && !/^\d{4}-\d{2}-\d{2}$/.test(raw)) return json({ error: 'bad_birth_date' }, 400, cors);
    const existing = isoDateOnly(current.birth_date);
    const next = raw || null;
    if (existing !== next) fields.birth_date = next;
  }
  if (body.country !== undefined) {
    const next = typeof body.country === 'string' && body.country.trim() ? body.country.trim().slice(0, 60) : null;
    if ((current.country ?? null) !== next) fields.country = next;
  }
  if (body.father_of_confession !== undefined) {
    const next = typeof body.father_of_confession === 'string' && body.father_of_confession.trim()
      ? body.father_of_confession.trim().slice(0, 120)
      : null;
    if ((current.father_of_confession ?? null) !== next) fields.father_of_confession = next;
  }
  if (body.college !== undefined) {
    const next = typeof body.college === 'string' && body.college.trim() ? body.college.trim().slice(0, 120) : null;
    if ((current.college ?? null) !== next) fields.college = next;
  }
  if (body.study_year !== undefined) {
    const next = typeof body.study_year === 'string' && body.study_year.trim() ? body.study_year.trim().slice(0, 30) : null;
    if ((current.study_year ?? null) !== next) fields.study_year = next;
  }
  if (body.username !== undefined) {
    const username = typeof body.username === 'string' ? body.username.trim().toLowerCase().slice(0, 40) : '';
    if (!username) return json({ error: 'missing_username' }, 400, cors);
    if (!/^[a-z0-9._-]{3,40}$/.test(username)) return json({ error: 'bad_username' }, 400, cors);
    // نفس اسم الدخول الحالي مش تغيير، ومش بيتحسب تعارض مع نفسه
    if (username !== (current.username ?? '').toLowerCase()) {
      if (await repo.usernameTaken(sql, username, user.id)) return json({ error: 'username_taken' }, 409, cors);
      fields.username = username;
    }
  }

  if (Object.keys(fields).length === 0) {
    return json({ user: publicUser(current), unchanged: true }, 200, cors);
  }

  const updated = await repo.updateSelf(sql, user.id, fields);
  if (!updated) return json({ error: 'not_found' }, 404, cors);
  return json(
    {
      user: publicUser({
        ...current,
        name: updated.name,
        username: updated.username,
        phone: updated.phone,
        birth_date: updated.birth_date,
        country: updated.country,
        father_of_confession: updated.father_of_confession,
        college: updated.college,
        study_year: updated.study_year,
      }),
    },
    200,
    cors,
  );
}

async function restoreLocation(request, sql, user, placeId, cors) {
  if (!RECORD_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
  const scope = branchScope(user);
  const row =
    user.role === 'servant'
      ? await repo.placeForServant(sql, null, placeId, user.id)
      : await repo.placeForAdmin(sql, null, placeId, scope, sectionScope(user));
  if (!row) return json({ error: 'not_found' }, 404, cors);

  // history_id: إرجاع لسجل معيّن. من غيره: آخر موقع قبل التغيير الأخير (زي الأول).
  const body = await readJson(request);
  let target = null;
  if (typeof body.history_id === 'string' && body.history_id) {
    if (!isUuid(body.history_id)) return json({ error: 'bad_request' }, 400, cors);
    const entry = await repo.locationChangeById(sql, placeId, body.history_id);
    if (!entry) return json({ error: 'not_found' }, 404, cors);
    target = { lat: entry.lat, lon: entry.lon, accuracy: entry.accuracy_m };
  } else {
    const last = await repo.lastLocationChange(sql, placeId);
    if (!last || last.prev_lat == null || last.prev_lon == null) {
      return json({ error: 'nothing_to_restore' }, 400, cors);
    }
    target = { lat: last.prev_lat, lon: last.prev_lon, accuracy: last.prev_accuracy_m };
  }
  await repo.addLocationChange(sql, {
    placeId,
    lat: target.lat,
    lon: target.lon,
    accuracy: target.accuracy,
    userId: user.id,
    prevLat: row.lat,
    prevLon: row.lon,
    prevAccuracy: row.accuracy_m,
    restored: true,
  });
  await repo.savePlaceLocation(sql, placeId, target.lat, target.lon, target.accuracy);
  return json({ ok: true, lat: target.lat, lon: target.lon }, 200, cors);
}

async function updateDetails(request, sql, user, placeId, cors) {
  if (!RECORD_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
  const body = await readJson(request);
  const scope = branchScope(user);
  const row =
    user.role === 'servant'
      ? await repo.placeForServant(sql, null, placeId, user.id)
      : await repo.placeForAdmin(sql, null, placeId, scope);
  if (!row) return json({ error: 'not_found' }, 404, cors);

  const clean = (v, max = 200) => (typeof v === 'string' ? v.trim().slice(0, max) : null);
  const updated = await repo.updatePlaceDetails(sql, {
    placeId,
    buildingNo: clean(body.building_no, 40),
    floor: clean(body.floor, 40),
    apartmentNo: clean(body.apartment_no, 40),
    notes: clean(body.notes, 500),
    userId: user.id,
    branchId: scope,
  });
  if (!updated) return json({ error: 'server_error' }, 500, cors);
  return json({ place: updated }, 200, cors);
}

async function addPersonToPlace(request, sql, user, placeId, cors) {
  if (user.role !== 'servant') return json({ error: 'servant_only' }, 403, cors);
  const row = await repo.placeForServant(sql, null, placeId, user.id);
  if (!row) return json({ error: 'not_found' }, 404, cors);
  const body = await readJson(request);
  const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
  if (!name) return json({ error: 'missing_name' }, 400, cors);
  const person = await repo.addPerson(sql, {
    placeId,
    name,
    phone: typeof body.phone === 'string' ? body.phone.trim() : null,
    college: typeof body.college === 'string' ? body.college.trim() : null,
    studyYear: typeof body.study_year === 'string' ? body.study_year.trim() : null,
    town: typeof body.town === 'string' ? body.town.trim() : null,
  });
  if (!person) return json({ error: 'server_error' }, 500, cors);
  return json({ person }, 201, cors);
}

async function recordVisit(request, sql, user, today, cors) {
  if (!RECORD_ROLES.has(user.role)) return json({ error: 'forbidden' }, 403, cors);
  const body = await readJson(request);
  const campaignId = body.campaign_id;
  const placeId = body.place_id;
  const clientId = typeof body.client_id === 'string' ? body.client_id.trim().slice(0, 100) : '';
  const notes = typeof body.notes === 'string' ? body.notes.trim().slice(0, 1000) : null;
  const presentIds = Array.isArray(body.present_person_ids)
    ? body.present_person_ids.filter(isUuid).slice(0, 200)
    : [];

  if (!isUuid(campaignId) || !isUuid(placeId)) return json({ error: 'not_found' }, 404, cors);
  if (!clientId) return json({ error: 'missing_client_id' }, 400, cors);

  const scope = branchScope(user);
  const row =
    user.role === 'servant'
      ? await repo.placeForServant(sql, campaignId, placeId, user.id)
      : await repo.placeForAdmin(sql, campaignId, placeId, scope, sectionScope(user));
  if (!row) return json({ error: 'not_found' }, 404, cors);
  if (row.campaign_status !== 'open') return json({ error: 'campaign_closed' }, 409, cors);
  const endsOn = dateOnly(row.campaign_ends_on);
  if (endsOn && endsOn < today) return json({ error: 'campaign_ended', ends_on: endsOn }, 409, cors);

  const servantId = user.role === 'servant' ? user.id : (row.servant_id ?? user.id);
  const visit = await repo.insertVisit(sql, {
    assignmentId: row.assignment_id ?? null,
    campaignId,
    placeId,
    servantId,
    notes,
    clientId,
  });
  if (!visit) return json({ error: 'server_error' }, 500, cors);

  if (visit.created && presentIds.length) {
    await repo.insertVisitPeople(sql, visit.id, placeId, presentIds.join(','));
  }

  return json({ visit: { id: visit.id, visited_at: visit.visited_at, created: visit.created } }, 200, cors);
}

async function createCampaign(request, sql, user, cors) {
  const body = await readJson(request);
  const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
  const startsOn = body.starts_on;
  const endsOn = body.ends_on;
  const branchId = user.role === 'service_admin' ? body.branch_id : user.branch_id;

  if (!name) return json({ error: 'missing_name' }, 400, cors);
  if (!DATE_RE.test(String(startsOn)) || !DATE_RE.test(String(endsOn))) return json({ error: 'bad_dates' }, 400, cors);
  if (String(endsOn) < String(startsOn)) return json({ error: 'bad_dates' }, 400, cors);
  if (!isUuid(branchId)) return json({ error: 'missing_branch' }, 400, cors);

  const campaign = await repo.createCampaign(sql, {
    branchId,
    name,
    startsOn,
    endsOn,
    openedBy: user.id,
    section: targetSection(user, new URL(request.url), null) ?? 'boys',
  });
  if (!campaign) return json({ error: 'server_error' }, 500, cors);
  return json({ campaign: campaignView({ ...campaign, status: 'open' }, todayInCairo(new Date())) }, 201, cors);
}

async function closeCampaign(sql, user, campaignId, today, cors) {
  if (!isUuid(campaignId)) return json({ error: 'not_found' }, 404, cors);
  const campaign = await repo.closeCampaign(sql, campaignId, user.id, branchScope(user));
  if (!campaign) return json({ error: 'not_found' }, 404, cors);
  return json({ campaign: campaignView(campaign, today) }, 200, cors);
}

async function extendCampaign(request, sql, user, campaignId, today, cors) {
  if (!isUuid(campaignId)) return json({ error: 'not_found' }, 404, cors);
  const body = await readJson(request);
  const endsOn = body.ends_on;
  if (!DATE_RE.test(String(endsOn))) return json({ error: 'bad_dates' }, 400, cors);
  const campaign = await repo.extendCampaign(sql, campaignId, endsOn, branchScope(user));
  if (!campaign) return json({ error: 'cannot_extend' }, 400, cors);
  return json({ campaign: campaignView(campaign, today) }, 200, cors);
}

async function assignPlace(request, sql, user, cors) {
  const body = await readJson(request);
  const placeId = body.place_id;
  const servantId = body.servant_id;
  if (!isUuid(placeId) || !isUuid(servantId)) return json({ error: 'bad_request' }, 400, cors);

  const scope = branchScope(user);
  // الإسناد سنوي: المكان لخادم أو أكتر، ومش مربوط بحملة
  if (body.assign === false) {
    const removed = await repo.unassignPlaceServant(sql, { placeId, servantId, branchId: scope });
    if (!removed) return json({ error: 'not_found' }, 404, cors);
    return json({ removed: { place_id: placeId, servant_id: servantId } }, 200, cors);
  }

  const assignment = await repo.assignPlaceServant(sql, {
    placeId,
    servantId,
    branchId: scope,
    isPrimary: body.is_primary === true,
  });
  if (!assignment) return json({ error: 'not_allowed' }, 400, cors);
  return json({ assignment }, 201, cors);
}

// ================= إدارة الفروع والخدام (المالك وأمين الفرع) =================

// بيضيف مسؤول للفرع من غير ما يلمس المسؤولين التانيين
async function addBranchAdmin(request, sql, branchId, cors) {
  if (!isUuid(branchId)) return json({ error: 'not_found' }, 404, cors);
  const branch = await repo.getBranch(sql, branchId);
  if (!branch) return json({ error: 'not_found' }, 404, cors);

  const body = await readJson(request);
  const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
  const username = typeof body.username === 'string' ? body.username.trim().toLowerCase().slice(0, 40) : '';
  if (!name || !username) return json({ error: 'missing_name' }, 400, cors);
  if (await repo.usernameTaken(sql, username)) return json({ error: 'username_taken' }, 409, cors);

  const password = typeof body.password === 'string' && body.password.length >= 8 ? body.password : tempPassword();
  const salt = randomSalt();
  const hash = await hashPassword(password, salt, DEFAULT_ITERATIONS);

  const admin = await repo.insertServant(sql, {
    branchId,
    name,
    role: 'branch_admin',
    username,
    passwordHash: hash,
    salt,
    iterations: DEFAULT_ITERATIONS,
    phone: typeof body.phone === 'string' ? body.phone.trim() : null,
    // كل أمين على قسم: أولاد أو بنات
    section: SECTIONS.has(body.section) ? body.section : 'boys',
    mustChange: true,
  });
  if (admin?.conflict === 'username') return json({ error: 'username_taken' }, 409, cors);
  if (!admin) return json({ error: 'server_error' }, 500, cors);
  return json(
    { admin: { id: admin.id, name: admin.name, username: admin.username, section: admin.section }, temp_password: password },
    201,
    cors,
  );
}

async function setBranchAdmin(request, sql, user, branchId, cors) {
  if (!isUuid(branchId)) return json({ error: 'not_found' }, 404, cors);
  const branch = await repo.getBranch(sql, branchId);
  if (!branch) return json({ error: 'not_found' }, 404, cors);

  const body = await readJson(request);
  const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
  const username = typeof body.username === 'string' ? body.username.trim().toLowerCase().slice(0, 40) : '';
  if (!name || !username) return json({ error: 'missing_name' }, 400, cors);
  if (await repo.usernameTaken(sql, username)) return json({ error: 'username_taken' }, 409, cors);

  const password = typeof body.password === 'string' && body.password.length >= 8 ? body.password : tempPassword();
  const salt = randomSalt();
  const hash = await hashPassword(password, salt, DEFAULT_ITERATIONS);

  const previous = await repo.activeBranchAdmin(sql, branchId);
  await repo.deactivateBranchAdmins(sql, branchId);

  const admin = await repo.insertServant(sql, {
    branchId,
    name,
    role: 'branch_admin',
    username,
    passwordHash: hash,
    salt,
    iterations: DEFAULT_ITERATIONS,
    phone: typeof body.phone === 'string' ? body.phone.trim() : null,
    mustChange: true,
  });
  if (admin?.conflict === 'username') return json({ error: 'username_taken' }, 409, cors);
  if (!admin) return json({ error: 'server_error' }, 500, cors);

  return json(
    {
      admin: { id: admin.id, name: admin.name, username: admin.username },
      previous_admin: previous ? { id: previous.id, name: previous.name } : null,
      temp_password: password,
    },
    201,
    cors,
  );
}

async function adminRoutes(request, sql, user, url, path, cors) {
  const scope = branchScope(user);

  if (path === '/api/admin/servants' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    return json(
      { servants: await repo.listBranchServants(sql, branchId, targetSection(user, url, null)) },
      200,
      cors,
    );
  }

  if (path === '/api/admin/servants' && request.method === 'POST') {
    const body = await readJson(request);
    const branchId = targetBranch(user, url, body);
    if (!branchId) return json({ error: 'missing_branch' }, 400, cors);
    const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
    const username = typeof body.username === 'string' ? body.username.trim().toLowerCase().slice(0, 40) : '';
    if (!name || !username) return json({ error: 'missing_name' }, 400, cors);
    if (await repo.usernameTaken(sql, username)) return json({ error: 'username_taken' }, 409, cors);

    const password = typeof body.password === 'string' && body.password.length >= 8 ? body.password : tempPassword();
    const salt = randomSalt();
    const hash = await hashPassword(password, salt, DEFAULT_ITERATIONS);
    const created = await repo.insertServant(sql, {
      branchId,
      name,
      role: 'servant',
      username,
      passwordHash: hash,
      salt,
      iterations: DEFAULT_ITERATIONS,
      phone: typeof body.phone === 'string' ? body.phone.trim() : null,
      section: targetSection(user, url, body) ?? 'boys',
      mustChange: true,
    });
    if (created?.conflict === 'username') return json({ error: 'username_taken' }, 409, cors);
    if (!created) return json({ error: 'server_error' }, 500, cors);
    return json(
      { servant: { id: created.id, name: created.name, username: created.username, section: created.section }, temp_password: password },
      201,
      cors,
    );
  }

  let m = path.match(/^\/api\/admin\/servants\/([^/]+)\/active$/);
  if (m && request.method === 'POST') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const body = await readJson(request);
    const active = body.active !== false;
    const row = await repo.setServantActive(sql, m[1], active, scope);
    if (!row) return json({ error: 'not_found' }, 404, cors);
    return json({ servant: row }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/servants\/([^/]+)\/password$/);
  if (m && request.method === 'POST') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const target = await repo.servantBranch(sql, m[1]);
    if (!target || (scope && target.branch_id !== scope)) return json({ error: 'not_found' }, 404, cors);
    const password = tempPassword();
    const salt = randomSalt();
    const hash = await hashPassword(password, salt, DEFAULT_ITERATIONS);
    const updated = await repo.updatePassword(sql, m[1], hash, salt, DEFAULT_ITERATIONS);
    if (!updated) return json({ error: 'server_error' }, 500, cors);
    return json({ temp_password: password }, 200, cors);
  }

  if (path === '/api/admin/campaigns' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    return json(
      { campaigns: await repo.listCampaignsAll(sql, branchId, targetSection(user, url, null)) },
      200,
      cors,
    );
  }

  let mc = path.match(/^\/api\/admin\/campaigns\/([^/]+)\/delete-preview$/);
  if (mc && request.method === 'GET') {
    if (!isUuid(mc[1])) return json({ error: 'not_found' }, 404, cors);
    const preview = await repo.campaignDeletePreview(sql, {
      campaignId: mc[1],
      branchId: targetBranch(user, url, null) ?? scope,
      section: targetSection(user, url, null),
    });
    if (!preview) return json({ error: 'not_found' }, 404, cors);
    return json({ preview }, 200, cors);
  }

  // تعديل الافتقاد: الاسم والتواريخ
  mc = path.match(/^\/api\/admin\/campaigns\/([^/]+)$/);
  if (mc && request.method === 'PATCH') {
    if (!isUuid(mc[1])) return json({ error: 'not_found' }, 404, cors);
    const body = await readJson(request);
    const name = typeof body.name === 'string' ? body.name.trim().slice(0, 120) : '';
    if (!name) return json({ error: 'missing_name' }, 400, cors);
    const startsOn = typeof body.starts_on === 'string' ? body.starts_on.trim() : '';
    const endsOn = typeof body.ends_on === 'string' ? body.ends_on.trim() : '';
    const isDay = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v);
    if (!isDay(startsOn) || !isDay(endsOn)) return json({ error: 'missing_dates' }, 400, cors);
    if (endsOn < startsOn) return json({ error: 'bad_dates' }, 400, cors);
    const campaign = await repo.updateCampaign(sql, {
      campaignId: mc[1],
      branchId: targetBranch(user, url, body) ?? scope,
      section: targetSection(user, url, body),
      name,
      startsOn,
      endsOn,
    });
    if (!campaign) return json({ error: 'not_found' }, 404, cors);
    return json(
      {
        campaign: {
          ...campaign,
          starts_on: dateOnly(campaign.starts_on),
          ends_on: dateOnly(campaign.ends_on),
        },
      },
      200,
      cors,
    );
  }

  // حذف الافتقاد نهائي بكل اللي جواه
  if (mc && request.method === 'DELETE') {
    if (!isUuid(mc[1])) return json({ error: 'not_found' }, 404, cors);
    const deleted = await repo.deleteCampaign(sql, {
      campaignId: mc[1],
      branchId: targetBranch(user, url, null) ?? scope,
      section: targetSection(user, url, null),
    });
    if (!deleted || !deleted.deleted) return json({ error: 'not_found' }, 404, cors);
    return json({ deleted }, 200, cors);
  }

  if (path === '/api/admin/places' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    return json(
      { places: await repo.listBranchPlaces(sql, branchId, targetSection(user, url, null)) },
      200,
      cors,
    );
  }

  if (path === '/api/admin/places' && request.method === 'POST') {
    const body = await readJson(request);
    const branchId = targetBranch(user, url, body);
    if (!branchId) return json({ error: 'missing_branch' }, 400, cors);
    const address = typeof body.address === 'string' ? body.address.trim().slice(0, 200) : '';
    if (!address) return json({ error: 'missing_address' }, 400, cors);
    const lat = body.lat == null ? null : Number(body.lat);
    const lon = body.lon == null ? null : Number(body.lon);
    const place = await repo.createPlace(sql, {
      branchId,
      address,
      floor: typeof body.floor === 'string' ? body.floor.trim() : null,
      apartmentNo: typeof body.apartment_no === 'string' ? body.apartment_no.trim() : null,
      lat: Number.isFinite(lat) ? lat : null,
      lon: Number.isFinite(lon) ? lon : null,
      notes: typeof body.notes === 'string' ? body.notes.trim() : null,
      section: targetSection(user, url, body) ?? 'boys',
    });
    if (!place) return json({ error: 'server_error' }, 500, cors);
    return json({ place }, 201, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)\/delete-preview$/);
  if (m && request.method === 'GET') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const branchId = targetBranch(user, url, null) ?? scope;
    const preview = await repo.placeDeletePreview(sql, {
      placeId: m[1],
      branchId,
      section: targetSection(user, url, null),
    });
    if (!preview) return json({ error: 'not_found' }, 404, cors);
    return json({ preview }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)\/name$/);
  if (m && request.method === 'PATCH') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const body = await readJson(request);
    const address = typeof body.address === 'string' ? body.address.trim().slice(0, 200) : '';
    if (!address) return json({ error: 'missing_address' }, 400, cors);
    const branchId = targetBranch(user, url, body) ?? scope;
    const place = await repo.renamePlace(sql, {
      placeId: m[1],
      address,
      userId: user.id,
      branchId,
      section: targetSection(user, url, body),
    });
    if (!place) return json({ error: 'not_found' }, 404, cors);
    return json({ place }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)$/);
  if (m && request.method === 'DELETE') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const branchId = targetBranch(user, url, null) ?? scope;
    const deleted = await repo.deletePlace(sql, {
      placeId: m[1],
      branchId,
      section: targetSection(user, url, null),
    });
    if (!deleted || !deleted.deleted) return json({ error: 'not_found' }, 404, cors);
    return json({ deleted }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)\/servants\/([^/]+)\/remove$/);
  if (m && request.method === 'POST') {
    if (!isUuid(m[1]) || !isUuid(m[2])) return json({ error: 'not_found' }, 404, cors);
    const branch = await repo.placeBranch(sql, m[1]);
    if (!branch || (scope && branch !== scope)) return json({ error: 'not_found' }, 404, cors);
    const removed = await repo.unassignPlaceServant(sql, { placeId: m[1], servantId: m[2], branchId: scope });
    if (!removed) return json({ error: 'not_found' }, 404, cors);
    return json({ removed: { place_id: m[1], servant_id: m[2] } }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)\/servants$/);
  if (m && request.method === 'POST') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const branch = await repo.placeBranch(sql, m[1]);
    if (!branch || (scope && branch !== scope)) return json({ error: 'not_found' }, 404, cors);
    const body = await readJson(request);
    if (!isUuid(body.servant_id)) return json({ error: 'bad_request' }, 400, cors);
    const assignment = await repo.assignPlaceServant(sql, {
      placeId: m[1],
      servantId: body.servant_id,
      branchId: scope,
    });
    if (!assignment) return json({ error: 'not_allowed' }, 400, cors);
    return json({ assignment }, 201, cors);
  }

  m = path.match(/^\/api\/admin\/places\/([^/]+)\/people$/);
  if (m && request.method === 'POST') {
    if (!isUuid(m[1])) return json({ error: 'not_found' }, 404, cors);
    const branch = await repo.placeBranch(sql, m[1]);
    if (!branch || (scope && branch !== scope)) return json({ error: 'not_found' }, 404, cors);
    // إضافة المخدومين من حق الخادم المسؤول عن المكان، مش الأمين
    return json({ error: 'servant_only' }, 403, cors);
  }

  if (path === '/api/admin/visits' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    const campaignId = url.searchParams.get('campaign_id');
    const limit = Number(url.searchParams.get('limit') || 200);
    const visits = await repo.visitLog(sql, {
      branchId,
      campaignId: isUuid(campaignId) ? campaignId : null,
      limit,
      section: targetSection(user, url, null),
    });
    return json({ visits }, 200, cors);
  }

  if (path === '/api/admin/report' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    let branches = await repo.branchReport(sql, branchId);
    // أمين الفرع بيشوف قسمه بس: الأرقام والأماكن بتتفلتر على قسمه
    const ownSection = targetSection(user, url, null);
    if (ownSection) branches = branches.map((b) => narrowBranchToSection(b, ownSection));
    // بنرجّع القسم مع التقرير عشان الشاشة تعرض قسم الأمين لوحده
    return json({ branches, totals: reportTotals(branches), section: ownSection }, 200, cors);
  }

  // أعياد الميلاد: قايمة الخدام والأمناء اللي عندهم تاريخ ميلاد على الفرع
  if (path === '/api/admin/birthdays' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    const rows = await repo.birthdaysForBranch(sql, branchId, targetSection(user, url, null));
    return json({ birthdays: rows }, 200, cors);
  }

  if (path === '/api/admin/attendance/days' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    return json({ days: await repo.listAttendanceDays(sql, branchId, targetSection(user, url, null)) }, 200, cors);
  }

  if (path === '/api/admin/attendance/days' && request.method === 'POST') {
    const body = await readJson(request);
    const day = body.day || todayInCairo(new Date());
    const branchId = targetBranch(user, url, body) ?? scope;
    if (!DATE_RE.test(String(day)) || !branchId) return json({ error: 'bad_dates' }, 400, cors);
    const created = await repo.ensureAttendanceDay(sql, {
      branchId,
      day,
      section: targetSection(user, url, body) ?? 'boys',
      createdBy: user.id,
    });
    return json({ day, created: Boolean(created) }, 201, cors);
  }

  if (path === '/api/admin/attendance' && request.method === 'GET') {
    const branchId = targetBranch(user, url, null) ?? scope;
    const day = url.searchParams.get('day') || todayInCairo(new Date());
    if (!DATE_RE.test(day)) return json({ error: 'bad_dates' }, 400, cors);
    return json(
      { day, rows: await repo.attendanceForDay(sql, { branchId, day, section: targetSection(user, url, null) }) },
      200,
      cors,
    );
  }

  // حفظ يوم كامل مرة واحدة: كل التعديلات اللي في الصفحة في طلب واحد
  if (path === '/api/admin/attendance/bulk' && request.method === 'POST') {
    const body = await readJson(request);
    const day = body.day || todayInCairo(new Date());
    const entries = Array.isArray(body.entries) ? body.entries : [];
    if (!DATE_RE.test(String(day)) || entries.length === 0) return json({ error: 'bad_request' }, 400, cors);
    if (entries.length > 200) return json({ error: 'too_many' }, 400, cors);

    const saved = [];
    for (const entry of entries) {
      const servantId = entry && entry.servant_id;
      const status = entry && entry.status;
      if (!isUuid(servantId)) return json({ error: 'bad_request' }, 400, cors);
      if (!['present', 'absent', 'excused'].includes(status)) return json({ error: 'bad_status' }, 400, cors);
      const target = await repo.servantBranch(sql, servantId);
      if (!target || (scope && target.branch_id !== scope)) return json({ error: 'not_found' }, 404, cors);
      const branchForDay = scope || target.branch_id || null;
      if (branchForDay) await repo.ensureAttendanceDay(sql, { branchId: branchForDay, day, createdBy: user.id });
      const row = await repo.upsertAttendance(sql, {
        servantId,
        day,
        status,
        recordedBy: user.id,
        note: entry && typeof entry.note === 'string' ? entry.note.trim().slice(0, 300) : null,
      });
      if (!row) return json({ error: 'server_error' }, 500, cors);
      saved.push({ servant_id: row.servant_id, status: row.status });
    }
    return json({ day, saved }, 200, cors);
  }

  m = path.match(/^\/api\/admin\/attendance\/days\/(\d{4}-\d{2}-\d{2})$/);
  if (m && request.method === 'DELETE') {
    if (!DATE_RE.test(m[1])) return json({ error: 'bad_dates' }, 400, cors);
    const deleted = await repo.deleteAttendanceDay(sql, { branchId: scope, day: m[1] });
    if (!deleted) return json({ error: 'not_found' }, 404, cors);
    return json({ day: m[1], deleted }, 200, cors);
  }

  if (path === '/api/admin/attendance' && request.method === 'POST') {
    const body = await readJson(request);
    const servantId = body.servant_id;
    const day = body.day || todayInCairo(new Date());
    const status = body.status;
    if (!isUuid(servantId) || !DATE_RE.test(String(day))) return json({ error: 'bad_request' }, 400, cors);
    if (!['present', 'absent', 'excused'].includes(status)) return json({ error: 'bad_status' }, 400, cors);
    const target = await repo.servantBranch(sql, servantId);
    if (!target || (scope && target.branch_id !== scope)) return json({ error: 'not_found' }, 404, cors);
    const branchForDay = scope ?? (await repo.servantBranch(sql, servantId))?.branch_id ?? null;
    if (branchForDay) {
      await repo.ensureAttendanceDay(sql, { branchId: branchForDay, day, createdBy: user.id });
    }
    const row = await repo.upsertAttendance(sql, {
      servantId,
      day,
      status,
      recordedBy: user.id,
      note: typeof body.note === 'string' ? body.note.trim().slice(0, 300) : null,
    });
    if (!row) return json({ error: 'server_error' }, 500, cors);
    return json({ attendance: row }, 200, cors);
  }

  return json({ error: 'not_found' }, 404, cors);
}
