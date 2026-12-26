import assert from 'node:assert/strict';
import bcrypt from 'bcryptjs';
import { createServer } from 'node:http';
import { after, before, test } from 'node:test';
import jwt from 'jsonwebtoken';
import { createApp } from '../src/app.js';

const secret = 'test-secret-with-at-least-32-characters-long';
const passwordHash = await bcrypt.hash('correct horse battery staple', 4);
const fakePool = {
  async query(_sql, values) {
    assert.deepEqual(values, ['+251911223344']);
    return {
      rows: [
        {
          id: 'd104b13c-10b3-4c50-8f04-233c7e7ae155',
          shop_id: '5eecf74a-69d1-49a5-82a8-574f2a2de366',
          shop_name: 'Primary Shop',
          display_name: 'Shop User',
          phone: '+251911223344',
          password_hash: passwordHash,
        },
      ],
    };
  },
};

const server = createServer(createApp({ pool: fakePool, jwtSecret: secret }));
let baseUrl;

before(async () => {
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  await new Promise((resolve, reject) =>
    server.close((error) => (error ? reject(error) : resolve())),
  );
});

test('valid login returns a signed token and shop identity', async () => {
  const response = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      phone: '+251 911 223344',
      password: 'correct horse battery staple',
    }),
  });

  assert.equal(response.status, 200);
  const body = await response.json();
  assert.equal(body.user.id, 'd104b13c-10b3-4c50-8f04-233c7e7ae155');
  assert.equal(body.user.shopName, 'Primary Shop');
  assert.equal(
    jwt.verify(body.accessToken, secret).shopId,
    '5eecf74a-69d1-49a5-82a8-574f2a2de366',
  );
  assert.ok(Date.parse(body.expiresAt) > Date.now());
});

test('invalid password is rejected without exposing account details', async () => {
  const response = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      phone: '+251911223344',
      password: 'wrong password',
    }),
  });

  assert.equal(response.status, 401);
  assert.deepEqual(await response.json(), { error: 'invalid_credentials' });
});

test('there is no public user registration endpoint', async () => {
  const response = await fetch(`${baseUrl}/api/auth/register`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ phone: '+251911223344', password: 'password' }),
  });

  assert.equal(response.status, 404);
});
