// Usage: npm run create-admin -- you@example.com
// The password is read from ADMIN_PASSWORD or typed at a hidden prompt. It is never a command argument.
import { createInterface } from 'node:readline';
import { loadConfig } from '../src/config.js';
import { audit, openDatabase } from '../src/db.js';
import { hashPassword, passwordProblem } from '../src/security.js';

const email = process.argv[2]?.trim().toLowerCase();
if (!email?.includes('@')) {
  console.error('Usage: npm run create-admin -- you@example.com');
  process.exit(1);
}

function askHidden(question) {
  return new Promise((resolve) => {
    const rl = createInterface({ input: process.stdin, output: process.stdout, terminal: true });
    process.stdout.write(question);
    rl._writeToOutput = () => {};
    rl.question('', (answer) => { rl.close(); process.stdout.write('\n'); resolve(answer); });
  });
}

const password = process.env.ADMIN_PASSWORD ?? await askHidden('New password (12+ characters): ');
const problem = passwordProblem(password);
if (problem) { console.error(problem); process.exit(1); }

const db = openDatabase(loadConfig().databasePath);
if (db.prepare('SELECT 1 FROM admins WHERE email = ?').get(email)) {
  console.error('That admin already exists.');
  process.exit(1);
}
db.prepare('INSERT INTO admins (email, password_hash, role, created_at) VALUES (?,?,?,?)')
  .run(email, await hashPassword(password), 'owner', new Date().toISOString());
audit(db, 'cli', 'admin.created', email, { role: 'owner' });
console.log(`Owner ${email} created.`);
