export function loadConfig(env = process.env) {
  const production = env.NODE_ENV === 'production';
  const config = {
    production,
    port: Number(env.PORT ?? 8787),
    host: env.HOST ?? '127.0.0.1',
    databasePath: env.DATABASE_PATH ?? './data/shieldly.sqlite',
    publicOrigin: (env.PUBLIC_ORIGIN ?? 'http://localhost:8787').replace(/\/$/, ''),
    paymentHosts: (env.PAYMENT_URL_ALLOWED_HOSTS ?? '')
      .split(',').map((h) => h.trim().toLowerCase()).filter(Boolean),
    trustProxy: env.TRUST_PROXY === 'true',
  };
  if (production && !config.publicOrigin.startsWith('https://')) {
    throw new Error('PUBLIC_ORIGIN must be https:// in production');
  }
  return config;
}
