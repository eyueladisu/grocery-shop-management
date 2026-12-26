import 'dotenv/config';

export function loadConfig(env = process.env) {
  const databaseUrl = env.DATABASE_URL?.trim();
  const jwtSecret = env.JWT_SECRET;
  const port = Number(env.PORT ?? 3000);

  if (!databaseUrl) {
    throw new Error('DATABASE_URL must be set.');
  }
  if (!jwtSecret || Buffer.byteLength(jwtSecret) < 32) {
    throw new Error('JWT_SECRET must be at least 32 bytes long.');
  }
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be a valid port number.');
  }

  return {
    databaseUrl,
    jwtSecret,
    port,
    databaseSsl: env.DATABASE_SSL === 'true',
    shopName: env.SHOP_NAME?.trim() || 'Ohana Grocery Shop',
  };
}
