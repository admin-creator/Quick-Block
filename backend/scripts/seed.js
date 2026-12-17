// DEVELOPMENT ONLY: adds two sample plans with placeholder prices.
import { randomUUID } from 'node:crypto';
import { loadConfig } from '../src/config.js';
import { audit, openDatabase } from '../src/db.js';
import { validatePlan } from '../src/plans.js';

const config = loadConfig();
if (config.production) { console.error('Refusing to seed in production.'); process.exit(1); }
const db = openDatabase(config.databasePath);
if (db.prepare('SELECT COUNT(*) AS n FROM plans').get().n) { console.log('Plans already exist.'); process.exit(0); }

const base = {
  name: { en: 'Supporter Monthly', hi: 'सपोर्टर मासिक' },
  priceMinor: 9900, currency: 'INR', period: 'monthly', sortOrder: 1,
  appleProductId: 'com.example.shieldly.supporter.monthly',
  features: {
    en: ['Sample plan: supports development', 'Safari ad and tracker rules (Safari only)', 'Selected-file checks (no malware engine yet)'],
    hi: ['नमूना प्लान: विकास में सहयोग', 'Safari विज्ञापन और ट्रैकर नियम (केवल Safari)', 'चुनी गई फ़ाइल की जाँच (अभी मैलवेयर इंजन नहीं)'],
  },
};
const samples = [base, {
  ...base,
  name: { en: 'Supporter Yearly', hi: 'सपोर्टर वार्षिक' },
  priceMinor: 99900, period: 'yearly', sortOrder: 2,
  appleProductId: 'com.example.shieldly.supporter.yearly',
}];

for (const sample of samples) {
  const { plan, errors } = validatePlan(sample, config);
  if (errors) throw new Error(JSON.stringify(errors));
  const id = randomUUID();
  const now = new Date().toISOString();
  db.prepare('INSERT INTO plans (id, draft, published, enabled, updated_at, published_at) VALUES (?,?,?,1,?,?)')
    .run(id, JSON.stringify(plan), JSON.stringify(plan), now, now);
  audit(db, 'seed', 'plan.created', id);
}
console.log('Added 2 sample plans.');
