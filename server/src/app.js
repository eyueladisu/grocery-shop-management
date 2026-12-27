import bcrypt from 'bcryptjs';
import express from 'express';
import helmet from 'helmet';
import jwt from 'jsonwebtoken';
import { normalizePhone } from './phone.js';
import { syncShop } from './sync.js';

function authenticateImageUser(jwtSecret) {
  return (request, response, next) => {
    const authorization = request.get('authorization') ?? '';
    const [scheme, token] = authorization.split(' ');
    if (scheme !== 'Bearer' || !token) {
      response.status(401).json({ error: 'login_required' });
      return;
    }

    try {
      const user = jwt.verify(token, jwtSecret);
      if (
        typeof user !== 'object' ||
        typeof user.sub !== 'string' ||
        typeof user.shopId !== 'string'
      ) {
        response.status(401).json({ error: 'login_required' });
        return;
      }
      request.imageUser = { userId: user.sub, shopId: user.shopId };
      next();
    } catch {
      response.status(401).json({ error: 'login_required' });
    }
  };
}

export function createApp({ pool, jwtSecret }) {
  if (!pool || !jwtSecret) {
    throw new Error('A database pool and JWT secret are required.');
  }

  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  app.use(express.json({ limit: '1mb' }));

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
        `SELECT users.id, users.shop_id, users.display_name, users.phone,
                users.password_hash, shops.name AS shop_name
         FROM users
         JOIN shops ON shops.id = users.shop_id
         WHERE users.phone = $1 AND users.active = TRUE`,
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
          shopName: user.shop_name,
          displayName: user.display_name,
          phone: user.phone,
        },
      });
    } catch (error) {
      next(error);
    }
  });

  const requireImageUser = authenticateImageUser(jwtSecret);
  app.get('/api/product-images', requireImageUser, async (request, response, next) => {
    const cursor = request.query.cursor ?? '0';
    if (typeof cursor !== 'string' || !/^\d+$/.test(cursor)) {
      response.status(400).json({ error: 'invalid_cursor' });
      return;
    }
    try {
      const result = await pool.query(
        `SELECT cursor, product_id, deleted
         FROM product_image_changes
         WHERE shop_id = $1 AND cursor > $2
         ORDER BY cursor
         LIMIT 100`,
        [request.imageUser.shopId, cursor],
      );
      response.json({
        changes: result.rows.map((row) => ({
          cursor: String(row.cursor),
          productId: row.product_id,
          deleted: row.deleted,
        })),
        nextCursor: result.rows.length
          ? String(result.rows.at(-1).cursor)
          : cursor,
      });
    } catch (error) {
      next(error);
    }
  });

  app.put(
    '/api/product-images/:productId',
    requireImageUser,
    express.raw({ type: ['image/jpeg', 'application/octet-stream'], limit: '1mb' }),
    async (request, response, next) => {
      const { productId } = request.params;
      if (!/^[0-9a-f-]{36}$/i.test(productId) || !Buffer.isBuffer(request.body) || request.body.length === 0) {
        response.status(400).json({ error: 'invalid_image' });
        return;
      }
      try {
        const result = await pool.query(
          `INSERT INTO product_image_changes (shop_id, product_id, image_data)
           SELECT shop_id, id, $3
           FROM products
           WHERE id = $1 AND shop_id = $2
           RETURNING cursor`,
          [productId, request.imageUser.shopId, request.body],
        );
        if (!result.rowCount) {
          response.status(404).json({ error: 'product_not_found' });
          return;
        }
        response.status(201).json({ cursor: String(result.rows[0].cursor) });
      } catch (error) {
        next(error);
      }
    },
  );

  app.delete(
    '/api/product-images/:productId',
    requireImageUser,
    async (request, response, next) => {
      const { productId } = request.params;
      if (!/^[0-9a-f-]{36}$/i.test(productId)) {
        response.status(400).json({ error: 'invalid_product_id' });
        return;
      }
      try {
        const result = await pool.query(
          `INSERT INTO product_image_changes (shop_id, product_id, deleted)
           SELECT shop_id, id, TRUE
           FROM products
           WHERE id = $1 AND shop_id = $2
           RETURNING cursor`,
          [productId, request.imageUser.shopId],
        );
        if (!result.rowCount) {
          response.status(404).json({ error: 'product_not_found' });
          return;
        }
        response.status(201).json({ cursor: String(result.rows[0].cursor) });
      } catch (error) {
        next(error);
      }
    },
  );

  app.get(
    '/api/product-images/:productId',
    requireImageUser,
    async (request, response, next) => {
      const { productId } = request.params;
      const cursor = request.query.cursor;
      if (
        !/^[0-9a-f-]{36}$/i.test(productId) ||
        typeof cursor !== 'string' ||
        !/^\d+$/.test(cursor)
      ) {
        response.status(400).json({ error: 'invalid_image_request' });
        return;
      }
      try {
        const result = await pool.query(
          `SELECT image_data, deleted
           FROM product_image_changes
           WHERE cursor = $1 AND product_id = $2 AND shop_id = $3`,
          [cursor, productId, request.imageUser.shopId],
        );
        if (!result.rowCount) {
          response.status(404).json({ error: 'image_not_found' });
          return;
        }
        if (result.rows[0].deleted) {
          response.status(410).json({ deleted: true });
          return;
        }
        response.type('image/jpeg').send(result.rows[0].image_data);
      } catch (error) {
        next(error);
      }
    },
  );

  app.post('/api/sync', async (request, response, next) => {
    const authorization = request.get('authorization') ?? '';
    const [scheme, token] = authorization.split(' ');
    if (scheme !== 'Bearer' || !token) {
      response.status(401).json({ error: 'login_required' });
      return;
    }

    let user;
    try {
      user = jwt.verify(token, jwtSecret);
    } catch {
      response.status(401).json({ error: 'login_required' });
      return;
    }
    if (
      typeof user !== 'object' ||
      typeof user.sub !== 'string' ||
      typeof user.shopId !== 'string'
    ) {
      response.status(401).json({ error: 'login_required' });
      return;
    }

    try {
      const result = await syncShop(
        pool,
        { userId: user.sub, shopId: user.shopId },
        request.body,
      );
      response.status(result.status).json(result.body);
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

    const status = error.status === 413 ? 413 : error.status === 400 ? 400 : 500;
    response.status(status).json({
      error: status === 400 ? 'invalid_request' : 'internal_server_error',
    });
  });

  return app;
}
