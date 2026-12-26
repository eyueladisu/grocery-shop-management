import 'dotenv/config';
import { createPool } from '../src/database.js';

const pool = createPool();
const shopName = process.env.SHOP_NAME?.trim();

if (!shopName) {
  console.error('Set SHOP_NAME in server/.env before creating the shop.');
  process.exitCode = 1;
} else {
  try {
    const result = await pool.query(
      `INSERT INTO shops (id, shop_key, name, currency_code)
       VALUES (gen_random_uuid(), 'primary', $1, 'ETB')
       ON CONFLICT (shop_key)
       DO UPDATE SET name = EXCLUDED.name, updated_at = NOW()
       RETURNING id, name`,
      [shopName],
    );
    console.log(`Primary shop is ready: ${result.rows[0].name} (${result.rows[0].id}).`);
  } catch (error) {
    console.error('Could not create the shop. Run "npm run db:migrate" first.', error);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}
