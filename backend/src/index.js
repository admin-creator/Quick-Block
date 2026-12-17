import { loadConfig } from './config.js';
import { openDatabase } from './db.js';
import { createApp } from './server.js';

const config = loadConfig();
const db = openDatabase(config.databasePath);
createApp({ db, config }).listen(config.port, config.host, () => {
  console.log(`Shieldly API on http://${config.host}:${config.port}  (admin: ${config.publicOrigin}/admin/)`);
});
