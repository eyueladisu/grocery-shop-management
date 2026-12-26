import bcrypt from 'bcryptjs';
import express from 'express';
import helmet from 'helmet';
import jwt from 'jsonwebtoken';
import { normalizePhone } from './phone.js';

export function createApp({ pool, jwtSecret }) {
  if (!pool || !jwtSecret) {
    throw new Error('A database pool and JWT secret are required.');
  }

  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  app.use(express.json({ limit: '32kb' }));

  app.get('/healthz', (_request, response) => {
    response.json({ status: 'ok' });
  });

  app.post('/api/auth/login', async (request, response, next) => {
    const phone = normalizePhone(request.body?.phone);
    const password = request.body?.password;

    if (!phone || typeof password !== 'string' || password.length === 0) {
      response.status(400).json({ error: 'invalid_login_input' });
      return;
    }

    try {
      const result = await pool.query(
        `SELECT id, shop_id, display_name, phone, password_hash
         FROM users
         WHERE phone = $1 AND active = TRUE`,
        [phone],
      );
      const user = result.rows[0];
      if (!user || !(await bcrypt.compare(password, user.password_hash))) {
        response.status(401).json({ error: 'invalid_credentials' });
        return;
      }

      const token = jwt.sign(
        {
          shopId: user.shop_id,
          displayName: user.display_name,
        },
        jwtSecret,
        { subject: user.id, expiresIn: '12h' },
      );
      const claims = jwt.decode(token);

      response.json({
        accessToken: token,
        expiresAt: new Date(claims.exp * 1000).toISOString(),
        user: {
          id: user.id,
          shopId: user.shop_id,
          displayName: user.display_name,
          phone: user.phone,
        },
      });
    } catch (error) {
      next(error);
    }
  });

  app.use((request, response) => {
    response.status(404).json({ error: 'not_found' });
  });

  app.use((error, _request, response, next) => {
    console.error(error);
    if (response.headersSent) {
      next(error);
      return;
    }

    const status = error.status === 400 ? 400 : 500;
    response.status(status).json({
      error: status === 400 ? 'invalid_request' : 'internal_server_error',
    });
  });

  return app;
}
