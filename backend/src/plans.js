export const PERIODS = ['weekly', 'monthly', 'quarterly', 'halfyearly', 'yearly'];
export const CURRENCIES = { INR: 2, USD: 2, EUR: 2, GBP: 2, JPY: 0 };
const MAX_MINOR = 100_000_000;

// Claims the product cannot honestly make. Extend as needed; this is a safety net, not legal review.
const FORBIDDEN_CLAIMS = [
  /virus[- ]?free/i, /system[- ]?wide/i, /all (installed )?apps/i, /every app/i, /whole (iphone|phone|device)/i,
];

export function paymentUrlProblem(value, allowedHosts) {
  let url;
  try { url = new URL(value); } catch { return 'Enter a full URL, for example https://pay.example.com/plan.'; }
  if (url.protocol !== 'https:') return 'Payment URL must use https.';
  if (url.username || url.password) return 'Payment URL must not contain a username or password.';
  if (url.port) return 'Payment URL must not specify a port.';
  if (!allowedHosts.includes(url.hostname.toLowerCase())) {
    return allowedHosts.length
      ? `Host is not allowed. Allowed: ${allowedHosts.join(', ')}.`
      : 'No payment hosts are configured on the server (PAYMENT_URL_ALLOWED_HOSTS).';
  }
  if ([...url.searchParams.keys()].some((k) => /secret|token|api[_-]?key|password/i.test(k))) {
    return 'Payment URL must not carry secrets in its query string.';
  }
  return null;
}

function text(value) {
  return typeof value === 'string' ? value.trim() : '';
}

/** Returns { plan } when valid, otherwise { errors: { field: message } }. Unknown fields are dropped. */
export function validatePlan(input, { paymentHosts }) {
  const errors = {};
  const source = input && typeof input === 'object' ? input : {};
  const plan = {
    name: { en: text(source.name?.en), hi: text(source.name?.hi) },
    priceMinor: source.priceMinor,
    currency: text(source.currency).toUpperCase(),
    period: text(source.period),
    features: { en: [], hi: [] },
    appleProductId: text(source.appleProductId),
    paymentUrl: text(source.paymentUrl),
    sortOrder: source.sortOrder ?? 0,
  };

  if (!plan.name.en || plan.name.en.length > 60) errors['name.en'] = 'English name is required (max 60 characters).';
  if (plan.name.hi.length > 60) errors['name.hi'] = 'Hindi name must be at most 60 characters.';
  if (!Number.isInteger(plan.priceMinor) || plan.priceMinor <= 0 || plan.priceMinor > MAX_MINOR) {
    errors.priceMinor = 'Price must be greater than zero and within limits.';
  }
  if (!Object.hasOwn(CURRENCIES, plan.currency)) errors.currency = `Choose one of: ${Object.keys(CURRENCIES).join(', ')}.`;
  if (!PERIODS.includes(plan.period)) errors.period = `Choose one of: ${PERIODS.join(', ')}.`;

  for (const lang of ['en', 'hi']) {
    const raw = Array.isArray(source.features?.[lang]) ? source.features[lang] : [];
    const list = raw.map(text).filter(Boolean);
    if (list.length > 12 || list.some((f) => f.length > 140)) {
      errors[`features.${lang}`] = 'Up to 12 features, 140 characters each.';
    }
    plan.features[lang] = list;
  }
  if (!plan.features.en.length) errors['features.en'] = 'Add at least one English feature.';

  for (const lang of ['en', 'hi']) {
    const all = [plan.name[lang], ...plan.features[lang]].join('\n');
    if (FORBIDDEN_CLAIMS.some((re) => re.test(all))) {
      errors[`features.${lang}`] = 'Remove claims the app cannot support (e.g. "virus-free", "system-wide", "all apps").';
    }
  }

  if (!/^[A-Za-z0-9._]{3,100}$/.test(plan.appleProductId)) {
    errors.appleProductId = 'Enter the App Store Connect product ID (letters, numbers, dots, underscores).';
  }
  if (plan.paymentUrl) {
    const problem = paymentUrlProblem(plan.paymentUrl, paymentHosts);
    if (problem) errors.paymentUrl = problem;
  }
  if (!Number.isInteger(plan.sortOrder) || plan.sortOrder < 0 || plan.sortOrder > 999) {
    errors.sortOrder = 'Order must be a whole number from 0 to 999.';
  }

  return Object.keys(errors).length ? { errors } : { plan };
}

/** What the iOS app receives. Deliberately omits paymentUrl: the app sells through In-App Purchase only. */
export function toAppPlan(id, published) {
  const { name, priceMinor, currency, period, features, appleProductId } = published;
  return {
    id, name, features, period, appleProductId,
    listPrice: { amountMinor: priceMinor, currency, exponent: CURRENCIES[currency] },
  };
}
