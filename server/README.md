# Ohana server foundation

This folder contains the first server stage: PostgreSQL setup, developer-managed
accounts, and the sign-in API. The phone app is not connected to it yet.

## Files in this stage

- `src/app.js` defines the health check and sign-in endpoint. It returns a
  12-hour token after checking the stored password hash.
- `src/config.js` loads settings and refuses to start with a missing or weak
  token secret.
- `src/database.js` creates the PostgreSQL connection pool.
- `src/phone.js` validates and standardizes international phone numbers.
- `src/server.js` starts the HTTP server and closes its database connection
  when stopped.
- `migrations/001_initial_schema.sql` creates the shop, user, product, sale,
  payment, and stock-history tables. Each record has a UUID primary key.
- `scripts/migrate.js` safely applies each numbered database migration once.
- `scripts/create-shop.js` creates or updates the one `primary` shop. Re-running
  it returns the same shop ID instead of adding another shop.
- `scripts/create-user.js` adds a user to that shop after prompting for their
  password without displaying it. Passwords are stored as bcrypt hashes.
- `test/auth.test.js` checks sign-in, rejected passwords, and that public
  registration is unavailable.
- `.env.example` shows required local settings; put real settings in `.env`.

## Run locally

1. Install Node.js 20 or newer and PostgreSQL.
2. Copy `.env.example` to `.env` and set `DATABASE_URL`, a random
   `JWT_SECRET` of at least 32 characters, and `SHOP_NAME`.
3. From this folder run `npm install`, then `npm run db:migrate`.
4. Run `npm run shop:create` once. It creates the shared primary shop.
5. Create each staff account with
   `npm run user:create -- --phone +251911223344 --name "Shop User"`.
   The script asks for the password without echoing it.
6. Start the API with `npm start`. Sign-in is at `POST /api/auth/login`.
   `GET /healthz` checks that the server process is running.
7. Run the focused checks with `npm test`.

`.env` and `node_modules/` are ignored by Git. Never commit a real `.env` or
password.
