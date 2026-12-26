import 'dotenv/config';
import bcrypt from 'bcryptjs';
import { randomUUID } from 'node:crypto';
import { stdin, stdout } from 'node:process';
import { createPool } from '../src/database.js';
import { normalizePhone } from '../src/phone.js';

function readArguments(args) {
  const values = {};
  for (let index = 0; index < args.length; index += 1) {
    const name = args[index];
    if (name === '--phone' || name === '--name') {
      values[name.slice(2)] = args[index + 1];
      index += 1;
    } else {
      throw new Error(`Unknown option: ${name}`);
    }
  }
  return values;
}

function readHiddenPassword() {
  if (!stdin.isTTY || typeof stdin.setRawMode !== 'function') {
    throw new Error('Run this script in a terminal so the password can be hidden.');
  }

  return new Promise((resolve, reject) => {
    stdout.write('Password (hidden): ');
    stdin.setRawMode(true);
    stdin.resume();
    stdin.setEncoding('utf8');
    let password = '';

    const finish = (error) => {
      stdin.setRawMode(false);
      stdin.pause();
      stdin.removeListener('data', onData);
      stdout.write('\n');
      if (error) reject(error);
      else resolve(password);
    };
    const onData = (character) => {
      if (character === '\u0003') {
        finish(new Error('User creation cancelled.'));
      } else if (character === '\r' || character === '\n') {
        finish();
      } else if (character === '\u007f' || character === '\b') {
        password = password.slice(0, -1);
      } else {
        password += character;
      }
    };

    stdin.on('data', onData);
  });
}

const pool = createPool();

try {
  const { phone: rawPhone, name } = readArguments(process.argv.slice(2));
  const phone = normalizePhone(rawPhone);
  if (!phone || typeof name !== 'string' || name.trim().length === 0) {
    throw new Error(
      'Use --phone +251... --name "Display Name" with a valid international phone number.',
    );
  }

  const password = await readHiddenPassword();
  if (password.length < 8) {
    throw new Error('Password must contain at least 8 characters.');
  }

  const shop = await pool.query(
    "SELECT id FROM shops WHERE shop_key = 'primary'",
  );
  if (shop.rowCount !== 1) {
    throw new Error('Create the primary shop first with "npm run shop:create".');
  }

  const passwordHash = await bcrypt.hash(password, 12);
  const result = await pool.query(
    `INSERT INTO users (id, shop_id, display_name, phone, password_hash)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, display_name, phone`,
    [randomUUID(), shop.rows[0].id, name.trim(), phone, passwordHash],
  );
  console.log(`Created user ${result.rows[0].display_name} (${result.rows[0].phone}).`);
} catch (error) {
  console.error('Could not create user:', error.message);
  process.exitCode = 1;
} finally {
  await pool.end();
}
