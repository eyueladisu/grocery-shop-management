# Ohana: Grocery Shop Management

An offline-first Android app for running a small grocery shop, built with Flutter. It tracks stock, sales, profit and customer credit, even without an internet connection.

> **Status:** In development. Core screens work with a local database, and multi-device sync is being tested.

## Features

- **Sales:** record sales by piece, weight, volume or pack
- **Product search:** browse by category (listed alphabetically) or search by name
- **Stock tracking:** manage cost price, selling price and stock levels
- **Expiry dates:** keep the same product in stock with different expiry dates
- **Customer credit:** save the customer's name, phone, items, prices and time of sale, and accept full or partial repayments
- **Reports:** review daily sales and profit
- **Offline first:** each phone keeps its own database and works without internet
- **Sync:** share data between devices through a server
- **User access:** accounts are added by the developer, with no public registration

## Screens

| Screen | Purpose |
|---|---|
| Home | Overview of the shop |
| Sell | Create cash and credit sales |
| Products | Manage products and stock |
| Credit | Track customer balances and payments |
| Reports | View sales and profit |

## Tech Stack

- **App:** Flutter (Dart)
- **Server:** Node.js (20+), Express
- **Server database:** PostgreSQL
- **Local database:** Drift (SQLite)
- **Platform:** Android

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- Android Studio or the Android SDK command-line tools
- An Android phone or emulator

### Installation

```bash
git clone git@github.com:eyueladisu/grocery-shop-management.git
cd grocery-shop-management
flutter pub get
dart run build_runner build
flutter run
```

## Deploy the Server

The backend and database files are in the `server/` folder. These steps use [Neon](https://neon.com) for PostgreSQL and [Render](https://render.com) for the API. Both have free plans, but a free Render service sleeps after 15 minutes without traffic, so the first request can take about a minute.

### 1. Create the database

1. Create a project on Neon.
2. Copy its connection string (it starts with `postgresql://`).

### 2. Set up the tables, shop and users

Run these on your computer. In `server/.env`, set `DATABASE_URL` to the Neon connection string, set `JWT_SECRET` to a random value of at least 32 characters, and set `SHOP_NAME`.

```bash
cd server
npm install
npm run db:migrate
npm run shop:create
npm run user:create -- --phone +251911223344 --name "Shop User"
```

Run the last command once for each user, with their own phone number.

### 3. Deploy the API

1. Push the project to GitHub.
2. On Render, create a **Web Service** from this repository.
3. Use these settings:

| Setting | Value |
|---|---|
| Root Directory | `server` |
| Build Command | `npm install` |
| Start Command | `npm start` |

4. Add the environment variables `DATABASE_URL`, `JWT_SECRET`, `SHOP_NAME` and `NODE_ENV=production`.
5. Deploy, then open `https://YOUR-SERVICE.onrender.com/healthz` to check that it is running.

> Never commit `server/.env`. It contains passwords and secrets.

## Change the Server URL

The app reads the server address from `OHANA_API_URL`. Without it, the app uses `http://10.0.2.2:3000`, which works only on an Android emulator.

Pass your deployed address when building:

```bash
flutter build apk --release --dart-define=OHANA_API_URL=https://YOUR-SERVICE.onrender.com
```

The APK is created in `build/app/outputs/flutter-apk/`. Rebuild and reinstall it whenever the address changes.

Make sure `android/app/src/main/AndroidManifest.xml` contains this line, or the release APK cannot reach the server:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

## Roadmap

- [x] Screen UI
- [x] Local database
- [ ] Multi-device sync testing
- [ ] Product pictures
- [ ] Online backup

## Author

**Eyuel** ([@eyueladisu](https://github.com/eyueladisu))
