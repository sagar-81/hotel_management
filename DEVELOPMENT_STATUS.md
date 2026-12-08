# HotelFlow — Development Status

Last Updated: 2026-12-08

## Verified Environment
- **Flutter:** `3.38.1` (stable), **Dart:** `3.10.0`
- **Node.js:** `v24.15.0`, **npm:** `11.12.1`
- **Backend Stack:** Node.js (JavaScript, CommonJS) + Express.js + Sequelize + MySQL (`mysql2`) + Zod + JWT + Argon2 + Pino + Helmet + CORS + Rate Limiting + Swagger/OpenAPI + Socket.IO + Vitest/Supertest
- **Database Status:** Migrations and seeders are configured for MySQL (`127.0.0.1:3306`, `hotelflow_dev`); MySQL server is pending local installation by the user.

---

## Milestone Progress

### Milestone 1 — Project Foundation (Completed & Tested)
- [x] Flutter Clean Architecture foundation (`hotel_management/lib/core/`, `lib/app/`, `lib/shared/`)
- [x] Material 3 blue theme, responsive breakpoints/scaffold, Dio client + auth interceptor, secure storage, router shell
- [x] Node.js + Express + Sequelize + MySQL modular monolith structure (`backend/src/`)
- [x] Environment validation (Zod), Pino structured logging, centralized error handling, standardized API responses, Swagger UI (`/docs`, `/docs.json`), Socket.IO foundation
- **Tested:** `flutter analyze` (0 issues), `npm run lint` (0 errors)

### Milestone 2 — Database & Authentication (Completed & Tested)
- [x] Sequelize models & migrations: `users`, `hotels`, `hotel_users`, `refresh_tokens`
- [x] Admin, Vendor, and Customer login + Customer registration
- [x] Short-lived JWT access tokens (signature, issuer, audience validated) + Argon2id password hashing
- [x] Refresh token rotation with SHA-256 hash storage and reuse detection
- [x] Role-based access control (`ADMIN`, `HOTEL_VENDOR`, `CUSTOMER`) and hotel-level tenant isolation middleware (`requireTenantAccess`)
- **Tested:** Unit tests (`auth-utils.test.js`, `auth-service.test.js`) and integration tests (`rbac-tenant.test.js`)

### Milestone 3 — Super Admin Foundation (Backend Completed & Tested; Flutter Admin UI Pending)
- [x] Real DB-backed Admin Dashboard (`GET /api/v1/admin/dashboard`) with date range filters (`today`, `yesterday`, `last_7_days`, `last_30_days`, `this_month`, `previous_month`, `custom`), separating enabled hotels from activity-based active hotels, plus graph series
- [x] Full Hotel Registration (`POST /api/v1/admin/hotels`) with `hotelCode`, owner info, address, branding, primary vendor account, and optional initial subscription inside a Sequelize transaction
- [x] Hotel status management (`ACTIVE`, `INACTIVE`, `PENDING`, `SUSPENDED`), soft archive (`PATCH /api/v1/admin/hotels/:id/archive`), and secure vendor password reset (`POST /api/v1/admin/hotels/:id/reset-vendor-password`)
- [x] Admin Audit Logs (`audit_logs` table, secret redaction, `GET /api/v1/admin/audit-logs`)
- [x] Flutter Super Admin UI shell & pages (`AdminShell`, `AdminDashboardPage`, `AdminHotelsPage`, `AdminPlansPage`, `AdminAuditLogsPage`) wired to `AdminDashboardCubit` & `AdminRemoteDataSource`

### Milestone 4 — Subscription System (Backend Completed & Tested; Expiry Jobs Pending)
- [x] `subscription_plans`, `subscriptions`, and `subscription_history` models, migrations, and plan seeders (`FREE`, `BASIC`, `PRO`, `ENTERPRISE`)
- [x] Plan CRUD + enable/disable + archive (`/api/v1/admin/subscriptions/plans`)
- [x] Hotel subscription assignment, permanent or fixed-duration free subscriptions, upgrades/downgrades, extensions, suspend/reactivate/cancel, and immutable history (`/api/v1/admin/hotels/:id/subscription*`)
- **Tested:** `subscriptions-service.test.js` + `rbac-tenant.test.js`
- [ ] Scheduled expiry / grace-period jobs & subscription enforcement middleware

### Milestone 5 — Hotel Configuration, Feature Toggles & Gateway Security (Backend Completed & Tested)
- [x] Platform feature flags (`platform_settings`) & hotel feature overrides (`hotel_feature_overrides`) with Platform → Subscription Plan → Hotel Override precedence & `requireFeature` middleware
- [x] Encrypted Razorpay Payment Gateway configuration (`hotel_payment_gateway_configs`) using AES-256-GCM (`ENCRYPTION_MASTER_KEY`), masked DTOs, and HMAC-SHA256 signature/webhook verification helpers
- **Tested:** `security-features-gateway.test.js`

### Milestone 6 — Hotel Vendor Operations (Backend Completed & Tested; Flutter Vendor UI Pending)
- [x] `categories`, `products` (with variants & add-ons), `tables`, `qr_codes` (secure opaque `publicToken`), `orders`, and `order_items` models & migrations
- [x] Tenant-scoped vendor APIs: `/api/v1/vendor/categories`, `/api/v1/vendor/products`, `/api/v1/vendor/tables`, `/api/v1/vendor/tables/:id/qr`, `/api/v1/vendor/orders`, and real DB-backed `/api/v1/vendor/dashboard`
- [x] Strict order status transition validation (`PENDING -> ACCEPTED -> PREPARING -> READY -> SERVED -> PAYMENT_PENDING -> PAID`, `REJECTED` requires reason) + Socket.IO real-time `order:status_updated` events
- [ ] Flutter Vendor UI screens & BLoCs

### Milestone 7 — Customer Experience (Backend Completed & Tested; Flutter Customer UI Pending)
- [x] Public QR Menu (`GET /api/v1/public/qr/:token`, `GET /api/v1/public/hotels/:slug/menu`)
- [x] Guest & authenticated customer order placement (`POST /api/v1/customer/orders`) with server-side price/variant/addon/tax calculation inside a Sequelize transaction + Socket.IO `order:created` emission
- [x] Order tracking (`GET /api/v1/customer/orders/:id`) with strict customer/guest ownership checks
- [ ] Flutter Customer UI screens & BLoCs

### Milestone 8 — Payments & Receipts (Backend Completed & Tested; Flutter Payment UI Pending)
- [x] `payment_transactions`, `payment_webhook_events`, and `receipts` models & migrations
- [x] Idempotent payment initiation (`POST /api/v1/customer/payments`), Razorpay signature verification (`POST /api/v1/customer/payments/verify`), and Razorpay webhook verification (`POST /api/v1/public/webhooks/razorpay/:hotelId`)
- [x] Vendor cash payment recording with staff/user attribution (`POST /api/v1/vendor/payments/cash`), automatic digital receipt generation (`GET /api/v1/customer/orders/:id/receipt`), and admin platform transactions (`GET /api/v1/admin/transactions`)
- [ ] Flutter Payment & Receipt UI screens

### Milestone 9 — Reports, Analytics & Scheduled Jobs (Backend Completed & Tested; Flutter Reports UI Pending)
- [x] Admin Revenue & Analytics Report (`GET /api/v1/admin/reports/revenue`) keeping platform subscription revenue strictly separate from hotel order collections (`SUCCESS` transactions only)
- [x] Vendor Sales & Best-Selling Products Report (`GET /api/v1/vendor/reports/sales`) scoped to `hotelId`
- [x] CSV Exports (`GET /api/v1/admin/reports/transactions/export`, `GET /api/v1/vendor/reports/sales/export`) with formula-injection protection
- [x] Scheduled Subscription Expiry & Grace Period job (`src/jobs/subscriptionExpiry.job.js`)
- [x] Admin Dashboard real DB revenue metrics wired into `GET /api/v1/admin/dashboard`
- [x] Rich Product Details (`dietaryType`, `ingredients`, `preparationVideoUrl`, Half/Full `variants`, hide/unhide toggles) & Post-Order Product Ratings (Backend + Flutter `VendorProductFormDialog` & `ProductRatingDialog`)
- [x] Hotel Policies (`termsAndConditions`, `privacyPolicy`), FAQs, Customer Feedback, Platform/Hotel Contact, and Live Chat with Text/Image/Sticker + Delivery/Read Ticks (Backend + Flutter `LiveChatPanel`, `AdminSupportPage`, `VendorSupportPage`, `CustomerSupportPage`)
- [x] Real-Time Kitchen & Payment Notifications with Sound Alert + Table Number (`notifications` table, Socket.IO `notification:new` / `kitchen:new_order`, Flutter `NotificationAlertService` & `VendorNotificationsPage`)
- [ ] Flutter Reports & Analytics UI screens

### Upcoming Milestones
- [ ] **Milestone 10:** Full End-to-End Integration, Security & Production Hardening
