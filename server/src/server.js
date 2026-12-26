import { createApp } from './app.js';
import { loadConfig } from './config.js';
import { createPool } from './database.js';

const config = loadConfig();
const pool = createPool(config);
const app = createApp({ pool, jwtSecret: config.jwtSecret });
const server = app.listen(config.port, () => {
  console.log(`Ohana server listening on port ${config.port}.`);
});

async function shutdown() {
  server.close(async (error) => {
    if (error) {
      console.error(error);
      process.exitCode = 1;
    }
    await pool.end();
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
