# HotelFlow Backend

Production-ready Node.js + Express + MySQL + Sequelize backend foundation for **HotelFlow**, a multi-tenant hotel and restaurant management SaaS platform.

## Architecture

Modular Monolithic Architecture following Clean Architecture principles:

- `src/config/` — Environment validation (Zod), MySQL Sequelize instance, Pino logger, CORS, Swagger/OpenAPI
- `src/core/` — Shared constants/enums, custom `AppError` hierarchy, JWT & Argon2id utilities, Zod validation, RBAC & tenant isolation middleware, standardized API responses
- `src/database/` — Sequelize models, centralized associations, CLI migrations, and development seeders
- `src/modules/` — Independent domain modules (`auth`, `admin`, `hotels`, `vendors`, and placeholders for upcoming modules)
- `src/realtime/` — Socket.IO server foundation for real-time order updates
- `src/routes/` — Versioned `/api/v1` router

## Prerequisites

- **Node.js** LTS (v20+ / v24 tested)
- **npm** v10+
- **MySQL** 8.0+ (works with **MySQL Workbench**)

## Setup

1. Install dependencies:
   ```bash
   cd backend
   npm install
   ```

2. Create `.env` from `.env.example`:
   ```bash
   cp .env.example .env
   ```
   Update `DB_*`, `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET` (minimum 32 characters each), and `CORS_ORIGINS` as needed.

3. Create the MySQL database (in MySQL Workbench or CLI):
   ```sql
   CREATE DATABASE hotelflow_dev CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   ```

## Database Migrations & Seeding

- Run all pending migrations:
  ```bash
  npm run db:migrate
  ```

- Undo the most recent migration:
  ```bash
  npm run db:migrate:undo
  ```

- Run development seeders (creates demo Admin, 2 Hotels, 2 Hotel Vendors, and 1 Customer):
  ```bash
  npm run db:seed
  ```
  Demo credentials (password `HotelFlow@123`):
  - Admin: `admin@hotelflow.local`
  - Vendor 1 (Grand Horizon Hotel): `vendor.grand@hotelflow.local`
  - Vendor 2 (Seaside Bistro & Inn): `vendor.bistro@hotelflow.local`
  - Customer: `customer@hotelflow.local`

- Undo seeders:
  ```bash
  npm run db:seed:undo
  ```

## Development & Production Commands

- Start development server with hot reload (`node --watch`):
  ```bash
  npm run dev
  ```

- Start production server:
  ```bash
  npm start
  ```

- Run ESLint:
  ```bash
  npm run lint
  ```

## Testing

- Run all unit and integration tests (Vitest + Supertest):
  ```bash
  npm test
  ```

- Run tests in watch mode:
  ```bash
  npm run test:watch
  ```

## API Documentation

When the server is running:
- Swagger UI: `http://localhost:3000/docs`
- OpenAPI JSON: `http://localhost:3000/docs.json`
- Health check: `GET http://localhost:3000/api/v1/health`
