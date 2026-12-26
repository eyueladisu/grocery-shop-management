import 'dotenv/config';
import { readdir, readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { createPool } from '../src/database.js';

const migrationDirectory = fileURLToPath(new URL('../migrations/', import.meta.url));
const pool = createPool();

try {
  const client = await pool.connect();
  try {
    await client.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        version TEXT PRIMARY KEY,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);

    const files = (await readdir(migrationDirectory))
      .filter((file) => /^\d+_.+\.sql$/.test(file))
      .sort();

    for (const file of files) {
      await client.query('BEGIN');
      try {
        await client.query('SELECT pg_advisory_xact_lock(7142031)');
        const migration = await client.query(
          'SELECT version FROM schema_migrations WHERE version = $1',
          [file],
        );
        if (migration.rowCount === 0) {
          await client.query(
            await readFile(new URL(`../migrations/${file}`, import.meta.url), 'utf8'),
          );
          await client.query('INSERT INTO schema_migrations (version) VALUES ($1)', [
            file,
          ]);
          console.log(`Applied ${file}.`);
        }
        await client.query('COMMIT');
      } catch (error) {
        await client.query('ROLLBACK');
        throw error;
      }
    }
  } finally {
    client.release();
  }
} catch (error) {
  console.error('Database migration failed:', error);
  process.exitCode = 1;
} finally {
  await pool.end();
}
