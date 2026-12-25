# Grocery Shop Management App

## Purpose

Android app for my cousin's small grocery shop in Ethiopia.

## Users

- Two or so users with equal authority, working in shifts, each on their own phone.
- No registration: the developer creates accounts. Log in again only when the session expires or after logout.

## Tech stack

- Flutter, with Drift (SQLite) for local storage
- Later: Node.js, Express, PostgreSQL for login and sync

## Offline and sync

- The app must work fully offline and sync through the server later.
- Every record uses a UUID.
- Expired login must never block offline sales.

## Features and screens

- Login
- Home: today's sales and profit, alerts, credit total, recent sales
- Sell: search by name, categories listed alphabetically, cart, cash or credit
- Products: add, edit, stock, expiry dates, low-stock alerts
- Credit: customers, history, full or partial repayment
- Reports: sales and profit by period, top products

## Business rules

- Currency is Ethiopian Birr. Store money as whole santim (integers).
- Products are sold by piece, weight, volume, pack, or singly from a pack.
- Biscuits are bought by the box and sold only by the pack.
- Each sale item saves quantity, selling price and cost price at the time of sale.
- Each sale saves date, time, user, and cash or credit. Credit sales need customer name and phone.
- Each payment is a separate record. Balance = credit total minus payments.
- Stock changes are saved as a history.

## Style

Forest green #0B3D2E, emerald #12A876, orange #FF9F1C, cream #FBF9F3, Poppins font, 24px corners.

## Current step

Setting up the Flutter project. Build one feature at a time, offline first. Explain code simply; I am learning.
