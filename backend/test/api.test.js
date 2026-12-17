import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { openDatabase } from '../src/db.js';
import { createApp } from '../src/server.js';
import { hashPassword } from '../src/security.js';
import { paymentUrlProblem } from '../src/plans.js';

let server, base, db;
const config = { production: false, paymentHosts: ['pay.example.com'], trustProxy: false, publicOrigin: '' };
const PASSWORD = 'correct horse battery';

before(async () => {
  db = openDatabase(':memory:');
  for (const [email, role] of [['owner@x.io', 'owner'], ['editor@x.io', 'editor'], ['viewer@x.io', 'viewer']]) {
    db.prepare('INSERT INTO admins (email, password_hash, role, created_at) VALUES (?,?,?,?)')
      .run(email, await hashPassword(PASSWORD), role, new Date().toISOString());
  }
  server = createApp({ db, config });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  base = `http://127.0.0.1:${server.address().port}`;
  config.publicOrigin = base;
});
after(() => server.close());

async function call(method, path, { body, session, token, headers = {} } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: {
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      ...(session ? { Cookie: session.cookie, 'X-CSRF-Token': session.csrf, Origin: base } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...headers,
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, headers: res.headers, data: await res.json().catch(() => null) };
}

async function login(email, password = PASSWORD) {
  const res = await call('POST', '/api/admin/login', { body: { email, password }, headers: { Origin: base } });
  assert.equal(res.status, 200);
  return { cookie: res.headers.get('set-cookie').split(';')[0], csrf: res.data.csrfToken, set: res.headers.get('set-cookie') };
}

const plan = (over = {}) => ({
  name: { en: 'Plus', hi: '' }, priceMinor: 9900, currency: 'INR', period: 'monthly',
  features: { en: ['Safari rules'], hi: [] }, appleProductId: 'com.example.plus',
  paymentUrl: 'https://pay.example.com/plus', sortOrder: 1, ...over,
});
const appToken = async () => (await call('POST', '/api/v1/app/sessions')).data.token;
const appPlans = async (token) => (await call('GET', '/api/v1/app/plans', { token })).data.plans;

test('app API requires a valid session', async () => {
  assert.equal((await call('GET', '/api/v1/app/plans')).status, 401);
  assert.equal((await call('GET', '/api/v1/app/plans', { token: 'x'.repeat(43) })).status, 401);
  const token = await appToken();
  assert.equal((await call('GET', '/api/v1/app/plans', { token })).status, 200);
  assert.equal((await call('DELETE', '/api/v1/app/sessions/current', { token })).status, 200);
  assert.equal((await call('GET', '/api/v1/app/plans', { token })).status, 401);
});

test('draft, publish, enable, edit, disable, remove lifecycle', async () => {
  const owner = await login('owner@x.io');
  const token = await appToken();
  let r = await call('POST', '/api/admin/plans', { session: owner, body: { plan: plan() } });
  assert.equal(r.status, 201);
  const id = r.data.id;
  assert.deepEqual(await appPlans(token), [], 'draft must not be visible');

  r = await call('POST', `/api/admin/plans/${id}/enabled`, { session: owner, body: { enabled: true, revision: 1 } });
  assert.equal(r.status, 409, 'cannot enable before publishing');

  r = await call('POST', `/api/admin/plans/${id}/publish`, { session: owner, body: { revision: 1 } });
  assert.equal(r.status, 200);
  r = await call('POST', `/api/admin/plans/${id}/enabled`, { session: owner, body: { enabled: true, revision: r.data.revision } });
  assert.equal(r.status, 200);
  let visible = await appPlans(token);
  assert.equal(visible[0].listPrice.amountMinor, 9900);
  assert.ok(!('paymentUrl' in visible[0]), 'payment URL is never sent to the app');

  r = await call('PUT', `/api/admin/plans/${id}`, { session: owner, body: { revision: r.data.revision, plan: plan({ priceMinor: 14900 }) } });
  assert.equal(r.data.hasUnpublishedChanges, true);
  assert.equal((await appPlans(token))[0].listPrice.amountMinor, 9900, 'edit stays private until published');

  const stale = await call('PUT', `/api/admin/plans/${id}`, { session: owner, body: { revision: 1, plan: plan() } });
  assert.equal(stale.status, 409);

  r = await call('POST', `/api/admin/plans/${id}/publish`, { session: owner, body: { revision: r.data.revision } });
  assert.equal((await appPlans(token))[0].listPrice.amountMinor, 14900);

  r = await call('POST', `/api/admin/plans/${id}/enabled`, { session: owner, body: { enabled: false, revision: r.data.revision } });
  assert.deepEqual(await appPlans(token), []);
  assert.equal((await call('DELETE', `/api/admin/plans/${id}`, { session: owner })).status, 200);
  assert.equal((await call('GET', '/api/admin/plans', { session: owner })).data.plans.length, 0);

  const actions = (await call('GET', '/api/admin/audit', { session: owner })).data.entries.map((e) => e.action);
  for (const a of ['plan.created', 'plan.published', 'plan.enabled', 'plan.draft_saved', 'plan.disabled', 'plan.removed']) {
    assert.ok(actions.includes(a), a);
  }
});

test('roles are enforced', async () => {
  const viewer = await login('viewer@x.io');
  const editor = await login('editor@x.io');
  assert.equal((await call('POST', '/api/admin/plans', { session: viewer, body: { plan: plan() } })).status, 403);
  const made = await call('POST', '/api/admin/plans', { session: editor, body: { plan: plan({ appleProductId: 'com.example.role' }) } });
  assert.equal(made.status, 201);
  assert.equal((await call('DELETE', `/api/admin/plans/${made.data.id}`, { session: editor })).status, 403);
  assert.equal((await call('GET', '/api/admin/audit', { session: editor })).status, 403);
  assert.equal((await call('GET', '/api/admin/admins', { session: viewer })).status, 403);
});

test('CSRF token and origin are required; cookie is HttpOnly and Strict', async () => {
  const owner = await login('owner@x.io');
  assert.match(owner.set, /HttpOnly/);
  assert.match(owner.set, /SameSite=Strict/);
  const noCsrf = await call('POST', '/api/admin/plans', { body: { plan: plan() }, headers: { Cookie: owner.cookie, Origin: base } });
  assert.equal(noCsrf.status, 403);
  const evil = await call('POST', '/api/admin/plans', {
    body: { plan: plan() }, headers: { Cookie: owner.cookie, 'X-CSRF-Token': owner.csrf, Origin: 'https://evil.example' },
  });
  assert.equal(evil.status, 403);
});

test('validation reports each bad field and blocks unsupported claims', async () => {
  const owner = await login('owner@x.io');
  const r = await call('POST', '/api/admin/plans', {
    session: owner,
    body: { plan: plan({ name: { en: '' }, priceMinor: -1, period: 'daily', paymentUrl: 'http://evil.example', appleProductId: '' }) },
  });
  assert.equal(r.status, 422);
  for (const f of ['name.en', 'priceMinor', 'period', 'paymentUrl', 'appleProductId']) assert.ok(r.data.fields[f], f);
  const claim = await call('POST', '/api/admin/plans/validate', {
    session: owner, body: { plan: plan({ features: { en: ['Keeps your whole iPhone virus-free'] } }) },
  });
  assert.equal(claim.status, 422);
});

test('payment URL rules', () => {
  const hosts = ['pay.example.com'];
  assert.equal(paymentUrlProblem('https://pay.example.com/a?plan=1', hosts), null);
  for (const bad of [
    'javascript:alert(1)', 'http://pay.example.com', 'https://pay.example.com.evil.io', 'https://u:p@pay.example.com',
    'https://pay.example.com:8443', 'https://pay.example.com/?api_key=abc', 'nonsense',
  ]) assert.ok(paymentUrlProblem(bad, hosts), bad);
});

test('audit log cannot be altered', () => {
  assert.throws(() => db.exec('DELETE FROM audit_log'), /append-only/);
  assert.throws(() => db.exec("UPDATE audit_log SET actor='x'"), /append-only/);
});

test('password change signs out other sessions; disabled admins lose access', async () => {
  const owner = await login('owner@x.io');
  const a = await login('viewer@x.io');
  const b = await login('viewer@x.io');
  const next = 'a brand new passphrase';
  assert.equal((await call('POST', '/api/admin/password', { session: a, body: { current: PASSWORD, next } })).status, 200);
  assert.equal((await call('GET', '/api/admin/me', { session: b })).status, 401);
  const list = (await call('GET', '/api/admin/admins', { session: owner })).data.admins;
  const id = list.find((x) => x.email === 'viewer@x.io').id;
  await call('POST', `/api/admin/admins/${id}/active`, { session: owner, body: { active: false } });
  assert.equal((await call('GET', '/api/admin/me', { session: a })).status, 401);
});

test('login is rate limited and gives one generic error', async () => {
  const attempt = (email) => call('POST', '/api/admin/login', { body: { email, password: 'wrong-password-x' }, headers: { Origin: base } });
  const unknown = await attempt('nobody@x.io');
  const known = await attempt('editor@x.io');
  assert.equal(unknown.data.message, known.data.message);
  let last;
  for (let i = 0; i < 6; i++) last = await attempt('target@x.io');
  assert.equal(last.status, 429);
});
