# Ohana server

This folder contains the PostgreSQL API for developer-managed accounts and
safe, offline-first synchronization.

## Files in this stage

- `src/app.js` defines the health check, sign-in endpoint, and authenticated
  sync endpoint. Sign-in returns a 12-hour token after checking the stored
  password hash.
- `src/sync.js` accepts UUID records in dependency order, stores idempotency
  receipts, reports stale product edits, and returns shop changes after a
  cursor.
- `src/config.js` loads settings and refuses to start with a missing or weak
  token secret.
- `src/database.js` creates the PostgreSQL connection pool.
- `src/phone.js` validates and standardizes international phone numbers.
- `src/server.js` starts the HTTP server and closes its database connection
  when stopped.
- `migrations/001_initial_schema.sql` creates the shop, user, product, sale,
  payment, and stock-history tables. Each record has a UUID primary key.
- `migrations/002_sync_protocol.sql` adds retry receipts and the incremental
  change feed.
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
   Choose a phone number not already used. The script asks you to choose a
   password (at least 8 characters) without echoing it.
6. Start the API with `npm start`. Sign-in is at `POST /api/auth/login`;
   synchronization is at `POST /api/sync`.
   `GET /healthz` checks that the server process is running.
7. Run the focused checks with `npm test`.
8. For an Android emulator, run the Flutter app with
   `flutter run --dart-define=OHANA_API_URL=http://10.0.2.2:3000`. For a phone
   on Wi-Fi, use the computer's local network address instead.

The app opens to Home and sales do not require signing in. The Home sync label
shows the outbox state; tap it to sync when a valid login and connection are
available. An expired token, failed password, or missing connection never
locks locally stored sales. Unacknowledged records stay queued on the phone.

New demo installations use stable shop, product, and dependency IDs so their
seed catalog is shared rather than duplicated across devices. On successful
login, the phone moves its local shop-scoped rows to the server shop ID in a
database transaction; pending outbox snapshots are refreshed with that ID.
When two devices edit the same product from different revisions, the server
rejects the stale edit and preserves both copies for review. Offline sales are
both retained; selling the last item on two phones can leave a stock
discrepancy that must be reconciled manually.

`.env` and `node_modules/` are ignored by Git. Never commit a real `.env` or
password.
