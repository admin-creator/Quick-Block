import { HttpError, send } from './http.js';
import { toAppPlan } from './plans.js';
import { createRateLimiter, newToken, sha256 } from './security.js';

const SESSION_MS = 30 * 24 * 60 * 60 * 1000;

/**
 * API used by the iOS app. Sessions are ANONYMOUS: they identify an install for rate limiting and
 * revocation, not a person, and they do not prove the caller is the genuine app. Only public plan
 * information is behind them. Add Apple App Attest before putting anything sensitive here.
 */
export function createAppRoutes({ db, clientIp }) {
  const issue = createRateLimiter(30, 60 * 60 * 1000);
  const read = createRateLimiter(120, 60 * 1000);

  function authenticate(req) {
    const token = /^Bearer ([\w-]{20,100})$/.exec(req.headers.authorization ?? '')?.[1];
    const row = token && db.prepare('SELECT token_hash FROM app_sessions WHERE token_hash = ? AND expires_at > ?')
      .get(sha256(token), Date.now());
    if (!row) throw new HttpError(401, 'unauthenticated', 'Session is missing or expired.');
    return row.token_hash;
  }

  return [
    ['POST', /^\/api\/v1\/app\/sessions$/, async (req, res) => {
      if (!issue.allow(clientIp(req))) throw new HttpError(429, 'rate_limited', 'Try again later.');
      const token = newToken();
      const expiresAt = Date.now() + SESSION_MS;
      db.prepare('DELETE FROM app_sessions WHERE expires_at <= ?').run(Date.now());
      db.prepare('INSERT INTO app_sessions VALUES (?,?,?)').run(sha256(token), new Date().toISOString(), expiresAt);
      send(res, 201, { token, expiresAt: new Date(expiresAt).toISOString() });
    }],

    ['DELETE', /^\/api\/v1\/app\/sessions\/current$/, async (req, res) => {
      db.prepare('DELETE FROM app_sessions WHERE token_hash = ?').run(authenticate(req));
      send(res, 200, {});
    }],

    ['GET', /^\/api\/v1\/app\/plans$/, async (req, res) => {
      const session = authenticate(req);
      if (!read.allow(session)) throw new HttpError(429, 'rate_limited', 'Try again later.');
      const rows = db.prepare(
        'SELECT id, published FROM plans WHERE enabled = 1 AND published IS NOT NULL AND deleted_at IS NULL',
      ).all();
      const plans = rows.map((r) => ({ id: r.id, data: JSON.parse(r.published) }))
        .sort((a, b) => a.data.sortOrder - b.data.sortOrder)
        .map((r) => toAppPlan(r.id, r.data));
      send(res, 200, { plans });
    }],
  ];
}
