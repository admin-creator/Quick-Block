import { randomUUID } from 'node:crypto';
import { audit, transaction } from './db.js';
import { HttpError, cookies, readJson, send } from './http.js';
import { CURRENCIES, PERIODS, validatePlan } from './plans.js';
import {
  createRateLimiter, hashPassword, newToken, passwordProblem, safeEqual, sha256, verifyPassword,
} from './security.js';

const SESSION_MS = 8 * 60 * 60 * 1000;
const RANK = { viewer: 1, editor: 2, owner: 3 };

export function createAdminRoutes({ db, config, clientIp }) {
  const loginByIp = createRateLimiter(20, 15 * 60 * 1000);
  const loginByEmail = createRateLimiter(5, 15 * 60 * 1000);
  const dummyHash = hashPassword(newToken()); // keeps timing similar for unknown e-mails
  const cookieName = config.production ? '__Host-shieldly_admin' : 'shieldly_admin';

  const cookie = (value, maxAge) =>
    `${cookieName}=${value}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${maxAge}${config.production ? '; Secure' : ''}`;

  function requireOrigin(req) {
    if (req.headers.origin !== config.publicOrigin) {
      throw new HttpError(403, 'bad_origin', 'Request origin is not allowed. Check PUBLIC_ORIGIN.');
    }
  }

  function authenticate(req, role) {
    const token = cookies(req)[cookieName];
    const row = token && db.prepare(
      `SELECT a.id, a.email, a.role, s.csrf_token, s.token_hash FROM admin_sessions s
       JOIN admins a ON a.id = s.admin_id WHERE s.token_hash = ? AND s.expires_at > ? AND a.active = 1`,
    ).get(sha256(token), Date.now());
    if (!row) throw new HttpError(401, 'unauthenticated', 'Sign in to continue.');
    if (req.method !== 'GET') {
      requireOrigin(req);
      if (!safeEqual(req.headers['x-csrf-token'], row.csrf_token)) {
        throw new HttpError(403, 'bad_csrf', 'Session check failed. Reload and try again.');
      }
    }
    if (RANK[row.role] < RANK[role]) throw new HttpError(403, 'forbidden', 'Your role does not allow this.');
    return row;
  }

  const planRow = (id) => {
    const row = db.prepare('SELECT * FROM plans WHERE id = ? AND deleted_at IS NULL').get(id);
    if (!row) throw new HttpError(404, 'not_found', 'Plan not found.');
    return row;
  };

  const presentPlan = (row) => ({
    id: row.id,
    draft: JSON.parse(row.draft),
    published: row.published ? JSON.parse(row.published) : null,
    enabled: Boolean(row.enabled),
    revision: row.revision,
    hasUnpublishedChanges: row.draft !== row.published,
    updatedAt: row.updated_at,
    publishedAt: row.published_at,
  });

  function checked(input) {
    const result = validatePlan(input, config);
    if (result.errors) throw new HttpError(422, 'validation', 'Check the highlighted fields.', result.errors);
    return result.plan;
  }

  function requireRevision(row, revision) {
    if (revision !== row.revision) {
      throw new HttpError(409, 'conflict', 'Someone else changed this plan. Reload before saving.');
    }
  }

  function requireUniqueProduct(productId, exceptId) {
    const rows = db.prepare('SELECT id, draft, published FROM plans WHERE deleted_at IS NULL').all();
    const clash = rows.some((r) => r.id !== exceptId && [r.draft, r.published]
      .some((json) => json && JSON.parse(json).appleProductId === productId));
    if (clash) {
      throw new HttpError(422, 'validation', 'Check the highlighted fields.',
        { appleProductId: 'Another plan already uses this product ID.' });
    }
  }

  const routes = [
    ['POST', /^\/api\/admin\/login$/, async (req, res) => {
      requireOrigin(req);
      const body = await readJson(req);
      const email = String(body.email ?? '').trim().toLowerCase();
      const password = String(body.password ?? '').slice(0, 200);
      if (!loginByIp.allow(clientIp(req)) || !loginByEmail.allow(email)) {
        throw new HttpError(429, 'rate_limited', 'Too many attempts. Try again in 15 minutes.');
      }
      const admin = db.prepare('SELECT * FROM admins WHERE email = ?').get(email);
      const ok = await verifyPassword(password, admin?.password_hash ?? await dummyHash);
      if (!ok || !admin?.active) {
        audit(db, email.slice(0, 200), 'login.failed');
        throw new HttpError(401, 'bad_credentials', 'E-mail or password is incorrect.');
      }
      loginByEmail.reset(email);
      const token = newToken();
      const csrf = newToken();
      db.prepare('DELETE FROM admin_sessions WHERE expires_at <= ?').run(Date.now());
      db.prepare('INSERT INTO admin_sessions VALUES (?,?,?,?)')
        .run(sha256(token), admin.id, csrf, Date.now() + SESSION_MS);
      audit(db, admin.email, 'login.succeeded');
      send(res, 200, { email: admin.email, role: admin.role, csrfToken: csrf },
        { 'Set-Cookie': cookie(token, SESSION_MS / 1000) });
    }],

    ['GET', /^\/api\/admin\/me$/, async (req, res) => {
      const me = authenticate(req, 'viewer');
      send(res, 200, {
        email: me.email, role: me.role, csrfToken: me.csrf_token,
        options: { periods: PERIODS, currencies: CURRENCIES, paymentHosts: config.paymentHosts },
      });
    }],

    ['POST', /^\/api\/admin\/logout$/, async (req, res) => {
      const me = authenticate(req, 'viewer');
      db.prepare('DELETE FROM admin_sessions WHERE token_hash = ?').run(me.token_hash);
      audit(db, me.email, 'logout');
      send(res, 200, {}, { 'Set-Cookie': cookie('', 0) });
    }],

    ['POST', /^\/api\/admin\/password$/, async (req, res) => {
      const me = authenticate(req, 'viewer');
      const body = await readJson(req);
      if (!loginByEmail.allow(`pw:${me.email}`)) {
        throw new HttpError(429, 'rate_limited', 'Too many attempts. Try again later.');
      }
      const admin = db.prepare('SELECT password_hash FROM admins WHERE id = ?').get(me.id);
      if (!await verifyPassword(String(body.current ?? ''), admin.password_hash)) {
        throw new HttpError(422, 'validation', 'Check the highlighted fields.', { current: 'Current password is wrong.' });
      }
      const problem = passwordProblem(body.next);
      if (problem) throw new HttpError(422, 'validation', 'Check the highlighted fields.', { next: problem });
      db.prepare('UPDATE admins SET password_hash = ? WHERE id = ?').run(await hashPassword(body.next), me.id);
      db.prepare('DELETE FROM admin_sessions WHERE admin_id = ? AND token_hash != ?').run(me.id, me.token_hash);
      audit(db, me.email, 'password.changed');
      send(res, 200, {});
    }],

    ['GET', /^\/api\/admin\/plans$/, async (req, res) => {
      authenticate(req, 'viewer');
      const rows = db.prepare('SELECT * FROM plans WHERE deleted_at IS NULL').all();
      const plans = rows.map(presentPlan).sort((a, b) => a.draft.sortOrder - b.draft.sortOrder);
      send(res, 200, { plans });
    }],

    ['POST', /^\/api\/admin\/plans\/validate$/, async (req, res) => {
      authenticate(req, 'editor');
      const body = await readJson(req);
      send(res, 200, { plan: checked(body.plan) });
    }],

    ['POST', /^\/api\/admin\/plans$/, async (req, res) => {
      const me = authenticate(req, 'editor');
      const body = await readJson(req);
      const plan = checked(body.plan);
      const id = randomUUID();
      transaction(db, () => {
        requireUniqueProduct(plan.appleProductId, id);
        db.prepare('INSERT INTO plans (id, draft, updated_at) VALUES (?,?,?)')
          .run(id, JSON.stringify(plan), new Date().toISOString());
        audit(db, me.email, 'plan.created', id, { after: plan });
      });
      send(res, 201, presentPlan(planRow(id)));
    }],

    ['PUT', /^\/api\/admin\/plans\/([\w-]+)$/, async (req, res, [id]) => {
      const me = authenticate(req, 'editor');
      const body = await readJson(req);
      const plan = checked(body.plan);
      transaction(db, () => {
        const row = planRow(id);
        requireRevision(row, body.revision);
        requireUniqueProduct(plan.appleProductId, id);
        db.prepare('UPDATE plans SET draft = ?, revision = revision + 1, updated_at = ? WHERE id = ?')
          .run(JSON.stringify(plan), new Date().toISOString(), id);
        audit(db, me.email, 'plan.draft_saved', id, { before: JSON.parse(row.draft), after: plan });
      });
      send(res, 200, presentPlan(planRow(id)));
    }],

    ['POST', /^\/api\/admin\/plans\/([\w-]+)\/publish$/, async (req, res, [id]) => {
      const me = authenticate(req, 'editor');
      const body = await readJson(req);
      transaction(db, () => {
        const row = planRow(id);
        requireRevision(row, body.revision);
        const draft = checked(JSON.parse(row.draft)); // re-check: the host allowlist may have changed
        const now = new Date().toISOString();
        db.prepare('UPDATE plans SET published = draft, published_at = ?, revision = revision + 1, updated_at = ? WHERE id = ?')
          .run(now, now, id);
        audit(db, me.email, 'plan.published', id,
          { before: row.published ? JSON.parse(row.published) : null, after: draft });
      });
      send(res, 200, presentPlan(planRow(id)));
    }],

    ['POST', /^\/api\/admin\/plans\/([\w-]+)\/enabled$/, async (req, res, [id]) => {
      const me = authenticate(req, 'editor');
      const body = await readJson(req);
      if (typeof body.enabled !== 'boolean') throw new HttpError(400, 'bad_request', 'enabled must be true or false.');
      transaction(db, () => {
        const row = planRow(id);
        requireRevision(row, body.revision);
        if (body.enabled && !row.published) {
          throw new HttpError(409, 'not_published', 'Publish the plan before enabling it.');
        }
        db.prepare('UPDATE plans SET enabled = ?, revision = revision + 1, updated_at = ? WHERE id = ?')
          .run(body.enabled ? 1 : 0, new Date().toISOString(), id);
        audit(db, me.email, body.enabled ? 'plan.enabled' : 'plan.disabled', id);
      });
      send(res, 200, presentPlan(planRow(id)));
    }],

    ['DELETE', /^\/api\/admin\/plans\/([\w-]+)$/, async (req, res, [id]) => {
      const me = authenticate(req, 'owner');
      transaction(db, () => {
        const row = planRow(id);
        const now = new Date().toISOString();
        db.prepare('UPDATE plans SET deleted_at = ?, enabled = 0, updated_at = ? WHERE id = ?').run(now, now, id);
        audit(db, me.email, 'plan.removed', id, { before: JSON.parse(row.draft) });
      });
      send(res, 200, {});
    }],

    ['GET', /^\/api\/admin\/admins$/, async (req, res) => {
      authenticate(req, 'owner');
      const admins = db.prepare('SELECT id, email, role, active FROM admins ORDER BY email').all();
      send(res, 200, { admins: admins.map((a) => ({ ...a, active: Boolean(a.active) })) });
    }],

    ['POST', /^\/api\/admin\/admins$/, async (req, res) => {
      const me = authenticate(req, 'owner');
      const body = await readJson(req);
      const email = String(body.email ?? '').trim().toLowerCase();
      const fields = {};
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) fields.email = 'Enter a valid e-mail.';
      if (!Object.hasOwn(RANK, body.role)) fields.role = 'Choose viewer, editor or owner.';
      const problem = passwordProblem(body.password);
      if (problem) fields.password = problem;
      if (db.prepare('SELECT 1 FROM admins WHERE email = ?').get(email)) fields.email = 'This admin already exists.';
      if (Object.keys(fields).length) throw new HttpError(422, 'validation', 'Check the highlighted fields.', fields);
      db.prepare('INSERT INTO admins (email, password_hash, role, created_at) VALUES (?,?,?,?)')
        .run(email, await hashPassword(body.password), body.role, new Date().toISOString());
      audit(db, me.email, 'admin.created', email, { role: body.role });
      send(res, 201, {});
    }],

    ['POST', /^\/api\/admin\/admins\/(\d+)\/active$/, async (req, res, [id]) => {
      const me = authenticate(req, 'owner');
      const body = await readJson(req);
      if (typeof body.active !== 'boolean') throw new HttpError(400, 'bad_request', 'active must be true or false.');
      if (Number(id) === me.id) throw new HttpError(409, 'self', 'You cannot disable your own account.');
      const target = db.prepare('SELECT email FROM admins WHERE id = ?').get(Number(id));
      if (!target) throw new HttpError(404, 'not_found', 'Admin not found.');
      db.prepare('UPDATE admins SET active = ? WHERE id = ?').run(body.active ? 1 : 0, Number(id));
      if (!body.active) db.prepare('DELETE FROM admin_sessions WHERE admin_id = ?').run(Number(id));
      audit(db, me.email, body.active ? 'admin.enabled' : 'admin.disabled', target.email);
      send(res, 200, {});
    }],

    ['GET', /^\/api\/admin\/audit$/, async (req, res) => {
      authenticate(req, 'owner');
      send(res, 200, { entries: db.prepare('SELECT * FROM audit_log ORDER BY id DESC LIMIT 200').all() });
    }],
  ];

  return routes;
}
