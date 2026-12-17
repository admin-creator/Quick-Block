import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createAdminRoutes } from './admin-routes.js';
import { createAppRoutes } from './app-routes.js';
import { HttpError, send } from './http.js';

const STATIC = {
  '/admin/': ['index.html', 'text/html; charset=utf-8'],
  '/admin/app.js': ['app.js', 'text/javascript; charset=utf-8'],
  '/admin/styles.css': ['styles.css', 'text/css; charset=utf-8'],
};
const ADMIN_DIR = new URL('../../admin/', import.meta.url);

export function createApp({ db, config }) {
  const clientIp = (req) => (config.trustProxy && req.headers['x-forwarded-for']?.split(',').at(-1).trim())
    || req.socket.remoteAddress || 'unknown';
  const context = { db, config, clientIp };
  const routes = [...createAppRoutes(context), ...createAdminRoutes(context)];

  return createServer(async (req, res) => {
    try {
      const { pathname } = new URL(req.url, 'http://placeholder');
      if (config.production) res.setHeader('Strict-Transport-Security', 'max-age=31536000');

      if (req.method === 'GET' && (pathname === '/' || pathname === '/admin')) {
        return send(res, 302, undefined, { Location: '/admin/' });
      }
      if (req.method === 'GET' && Object.hasOwn(STATIC, pathname)) {
        const [file, type] = STATIC[pathname];
        return send(res, 200, await readFile(new URL(file, ADMIN_DIR)), { 'Content-Type': type });
      }
      for (const [method, pattern, handler] of routes) {
        const match = method === req.method && pattern.exec(pathname);
        if (match) return await handler(req, res, match.slice(1));
      }
      throw new HttpError(404, 'not_found', 'Not found.');
    } catch (error) {
      if (res.headersSent) return res.end();
      if (error instanceof HttpError) {
        return send(res, error.status, { error: error.code, message: error.message, fields: error.fields });
      }
      console.error('Unhandled error:', error.message); // never log request bodies or tokens
      send(res, 500, { error: 'server_error', message: 'Something went wrong.' });
    }
  });
}
