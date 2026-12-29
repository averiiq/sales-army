# SalesArmy FMCG SaaS & POS Platform — Technical & Operational Handover Document

**Prepared Date:** December 29, 2026  
**Repository:** `github.com/averiiq/sales-army` (`main` branch, commit baseline `e828637` + Cloudflare & Supabase cutover)  
**Cloudflare Account:** `Salesarmyofficial@gmail.com's Account` (ID: `7a131b5e6fc25cd79cd106cc83568ef3`)  
**Cloudflare Zone:** `salesarmy.in` (Zone ID: `0a2c28d49e7e6759551c0c2251299a07`, Active, NS: `konnor.ns.cloudflare.com`, `tiffany.ns.cloudflare.com`)  
**Target Supabase Organization & Project:** `salesarmy` (`lkpxtoixgkfjhnjmdepo` / Ref: `icmxbfdqfukssgqyhvkh`, Region: `ap-south-1` Mumbai)  
**Live Domains:** Website `https://salesarmy.in` (`https://www.salesarmy.in`)  •  Admin Panel `https://cms.salesarmy.in`  
**Security Standard:** Zero live secrets, passwords, `service_role` keys, Razorpay secrets, Cloudflare API tokens, or DB passwords are printed in this document.

---

## 1. Executive Summary & Live Deployment Status

The SalesArmy platform is **live end-to-end on Cloudflare Workers (`salesarmy.in`, `www.salesarmy.in`, `cms.salesarmy.in`) and Supabase (`icmxbfdqfukssgqyhvkh`)**. All Vercel files, Render configs, unused Flutter dependency `cupertino_icons`, and legacy Firebase artifacts have been removed.

| Component | Verified Status (Dec 29, 2026) | Live URL / Technical Details |
| :--- | :--- | :--- |
| **Marketing Website** | **LIVE (`HTTP 200 OK`)** | Cloudflare Worker `salesarmy-website` bound to `https://salesarmy.in` & `https://www.salesarmy.in` (`AAAA` proxied, Full SSL, Always HTTPS ON). Legal footer links to `https://cms.salesarmy.in/legal`. |
| **Super Admin Panel & API** | **LIVE (`HTTP 200 OK`)** | Cloudflare Worker `sales-army` bound to `https://cms.salesarmy.in` (`/legal` returns `200`; `/.env`, `/wrangler.toml`, `/package.json`, `/server.js` blocked with `404`). Secrets (`SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`) uploaded cleanly. |
| **Supabase Database** | **LIVE (`ACTIVE_HEALTHY`)** | Project `salesarmy` (`icmxbfdqfukssgqyhvkh`), PostgreSQL `17.12.0.012` in `ap-south-1`. API: `https://icmxbfdqfukssgqyhvkh.supabase.co`. All **25 migrations** applied (`upToDate: true`) -> **21 tables**. |
| **Database SQL Dump** | **SAVED IN REPO** | Consolidated schema archive saved at [`supabase/backups/salesarmy_icmxbfdqfukssgqyhvkh_schema_dump.sql`](./supabase/backups/salesarmy_icmxbfdqfukssgqyhvkh_schema_dump.sql). |
| **Edge Function (`platform`)** | **DEPLOYED (`ACTIVE` v1)** | Backup/mobile parity API at `https://icmxbfdqfukssgqyhvkh.supabase.co/functions/v1/platform` (`--no-verify-jwt`), Razorpay keys & `ALLOWED_ORIGINS` active (`CORS HTTP 200`). |
| **Supabase Auth Config** | **UPDATED ON CLOUD** | Remote `auth.site_url = "https://salesarmy.in"` and `additional_redirect_urls` include `io.supabase.salesarmy://login-callback`, `https://salesarmy.in/**`, `https://www.salesarmy.in/**`, `https://cms.salesarmy.in/**`. |
| **Super Admin Login** | **VERIFIED LIVE (`HTTP 200`)** | Email: `salesarmyofficial@gmail.com` (`UUID: 474a795b-544a-4f63-9c34-80ade427d583`, `role: super_admin`). Verified `POST https://cms.salesarmy.in/api/auth/login` -> `200` and `GET /api/platform/all` -> `200` (`plans: 3`). |
| **Vercel & Unused Deps** | **REMOVED CLEANLY** | Deleted `vercel.json`, `vercel/`, `build-vercel.mjs`, `vercel_build.test.mjs`, `.vercel/`, `.env.vercel`, `render.yaml`, `.firebaserc`, `FIREBASE_CONFIG` (`app.js`), and `cupertino_icons` (`pubspec.yaml`); stripped server keys from `apps/mobile/.env`. |
| **Test Suites** | **74 / 74 PASSING** | `node --test apps/web-admin/test/*.test.mjs apps/web-admin/test/checkout.test.js apps/web-admin/test/security.test.js apps/web-admin/test/production_worker.test.js` passed (`0` failures); `flutter analyze --no-pub`: `0` errors. |
| **Android Release APK** | **REBUILT & VERIFIED** | Rebuilt `apps/mobile/build/app/outputs/flutter-apk/app-release.apk` (`73.4 MB` / `76,943,373` bytes, `29-12-2026 22:02`, SHA256 `96780862...47224`) embedding `icmxbfdqfukssgqyhvkh` + `https://cms.salesarmy.in` (`0` old ref / `0` `service_role`); still uses debug keystore fallback until `.jks` is added. |

---

## 2. System Architecture & Monorepo Layout

SalesArmy operates cleanly on **Cloudflare Workers + Supabase** (plus local Node `apps/web-admin/server.js` for local development):

```text
sales_army/
├── HANDOVER_DOCUMENT.md                  # This handover document (Markdown)
├── SalesArmy_Handover_Document.pdf       # Print/client-ready PDF version of this handover
├── deploy_platform.ps1                   # Syncs API & deploys Supabase Edge Function "platform" (icmxbfdqfukssgqyhvkh)
├── wrangler.toml                         # Root Cloudflare Worker config (cms.salesarmy.in -> apps/web-admin/_worker.js)
├── apps/
│   ├── mobile/                           # Flutter Android app (com.selxo.salesarmy; cupertino_icons removed)
│   │   ├── build_apk.ps1                 # Release APK/AAB builder (blocks service_role key bundling)
│   │   ├── dart_defines.json             # Gitignored build defines -> SUPABASE_URL, SUPABASE_ANON_KEY, PLATFORM_API_URL
│   │   └── lib/                          # Profile URL -> https://salesarmy.in; supabase_service.dart -> icmxbfdqfukssgqyhvkh
│   ├── web-admin/                        # Live Worker "sales-army" -> https://cms.salesarmy.in
│   │   ├── wrangler.toml & _worker.js    # Cloudflare Worker entrypoint serving SPA + /api/* + custom domain cms.salesarmy.in
│   │   ├── index.html, app.js, legal.html   # Legacy FIREBASE_CONFIG removed from app.js
│   │   ├── api/                          # handler.mjs, catalog.mjs, checkout.mjs, supabase.mjs, static.mjs
│   │   └── test/                         # 73 unit/module tests + live production_worker.test.js
│   └── website/                          # Live Worker "salesarmy-website" -> https://salesarmy.in & www.salesarmy.in
│       ├── wrangler.jsonc                # Custom domains: salesarmy.in, www.salesarmy.in
│       └── index.html                    # Legal link updated -> https://cms.salesarmy.in/legal
└── supabase/
    ├── config.toml                       # project_id = "icmxbfdqfukssgqyhvkh" + [auth] domains pushed
    ├── migrations/                       # 25 canonical sequential SQL migrations (applied)
    ├── functions/platform/index.ts       # Deno Edge Function (--no-verify-jwt)
    └── backups/                          # salesarmy_icmxbfdqfukssgqyhvkh_schema_dump.sql
```

---

## 3. Supabase Database, Plan Seed & Super Admin Governance

* **Dashboard:** `https://supabase.com/dashboard/project/icmxbfdqfukssgqyhvkh`
* **Organization:** `salesarmy` (`lkpxtoixgkfjhnjmdepo`), **Ref:** `icmxbfdqfukssgqyhvkh`, **Engine:** PostgreSQL `17.12.0.012` (`ap-south-1`).
* **Super Admin Login (`https://cms.salesarmy.in`):** `salesarmyofficial@gmail.com` (`UUID: 474a795b-544a-4f63-9c34-80ade427d583`, `role: 'super_admin'`, initial owner passcode stored securely in an approved password manager).

### Verified 21 Public Tables (Row-Level Security & Atomic RPCs)

| Domain Group | Verified Table Names (21 Total) | Key Security Triggers & Atomic RPCs |
| :--- | :--- | :--- |
| **Identity & Tenancy (2)** | `tenants` (`SA-USR-XXXX`), `profiles` | `handle_new_user()`, `sync_profile_email()`, `protect_tenant_governance`, `protect_tenant_user_code`, `protect_profile_authority` |
| **Catalog & Parties (3)** | `categories`, `products`, `shops` | `enforce_plan_entitlements()` (plan quotas & locked capabilities), `protect_shop_balance` |
| **Orders, Invoices & Ledger (5)** | `orders`, `order_items`, `invoices`, `payments`, `ledger_entries` | `protect_order_contents`, atomic RPCs `sync_save_order()`, `record_invoice()`, `record_payment()`, `cancel_invoice()` |
| **Operations & Sync (5)** | `purchases`, `expenses`, `visits`, `reminders`, `client_mutations` | Per-tenant registers + deterministic deduplication via `client_mutations` |
| **SaaS Platform & Hardware (6)** | `platform_settings`, `subscription_checkouts`, `printer_hardware_orders`, `notifications`, `feedback`, `admin_audit_logs` | `protect_setting_secrets`, `reserve_subscription_checkout()`, `settle_subscription_checkout()`, Realtime on `notifications` |

*(Seeded defaults in `platform_settings`: `Startup` (`₹399/mo`, `14` features), `Grow` (`₹599/mo`, `20` features), `Enterprise` (`₹899/mo`, all `26` features), 2 thermal printer options, and 2 subscription add-ons. Note: former retired ref `ivwvqpeivnltshrxjhjx.supabase.co` returned `NXDOMAIN`, so legacy rows could not be migrated.)*

---

## 4. Cloudflare Configuration, Environment Matrix & Ownership

### 4.1 Live Cloudflare Zone & Workers
* **Zone:** `salesarmy.in` (`0a2c28d49e7e6759551c0c2251299a07`) — Active on `konnor.ns.cloudflare.com` & `tiffany.ns.cloudflare.com` (`SSL: Full`, `Always Use HTTPS: ON`, `Automatic HTTPS Rewrites: ON`).
* **Custom Domains Active (`workers/domains` + proxied `AAAA` DNS):**
  * `salesarmy.in` & `www.salesarmy.in` -> Worker `salesarmy-website` (static site from `apps/website/`)
  * `cms.salesarmy.in` -> Worker `sales-army` (Admin Console SPA + REST API from `apps/web-admin/`)

### 4.2 Environment Variable Matrix (Zero Secrets Printed)

| Variable Name | Where Configured | Visibility / Constraint |
| :--- | :--- | :--- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Cloudflare Worker `[vars]`, `dart_defines.json`, `.env` | Public keys targeting `icmxbfdqfukssgqyhvkh` (RLS enforced). |
| `PLATFORM_API_URL` | `apps/mobile/dart_defines.json` | Set to `https://cms.salesarmy.in` (falls back to Supabase Edge Function `platform` if omitted). |
| `ALLOWED_ORIGINS` | Cloudflare Worker `[vars]` & Supabase Edge Secret | Set to `https://cms.salesarmy.in,https://salesarmy.in,https://www.salesarmy.in`. |
| `SUPABASE_SERVICE_ROLE_KEY` | Cloudflare Worker Secret (`sales-army`), `apps/web-admin/.env` | **SECRET:** Bypasses RLS. Never put in `dart_defines.json` or browser files. |
| `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET` | Cloudflare Worker Secret (`sales-army`), Supabase Edge, `.env` | **SECRET (`KEY_SECRET`):** Active on both Worker & Edge; set live `rzp_live_*` keys before taking live payments. |
| `RAZORPAY_WEBHOOK_SECRET` | Admin Gateway UI / Worker Secret / Edge Secret | **SECRET:** Add when subscribing `https://cms.salesarmy.in/api/checkout/webhook` to `payment_link.paid` on Razorpay. |
| `DATABASE_URL` | Local `.env` / CLI only | **SECRET:** Reset Postgres password in Supabase Dashboard if direct `psql` is needed (`supabase db push`/`query` work via CLI token). |

### 4.3 Account Ownership Checklist

| External Service | Verified Identifier / Owner | Notes / Transfer Action |
| :--- | :--- | :--- |
| **Cloudflare Account** | `Salesarmyofficial@gmail.com's Account` (`7a131b5e6fc25cd79cd106cc83568ef3`) | **Owned (`salesarmyofficial@gmail.com`)** — Rotate temporary CLI API tokens cleanly after handover. |
| **Supabase Org & Project** | `salesarmy` (`lkpxtoixgkfjhnjmdepo` / `icmxbfdqfukssgqyhvkh`) | **Owned (`salesarmyofficial@gmail.com`)** — Configure Pro PITR backups when scaling. |
| **Domain Registrar (`salesarmy.in`)** | Nameservers already pointed to Cloudflare (`konnor` / `tiffany`) | `[CLIENT TO CONFIRM REGISTRAR]` — Ensure GoDaddy domain auto-renew & lock remain active. |
| **GitHub Repository** | `github.com/averiiq/sales-army` (`main`) | `[CLIENT TO CONFIRM GITHUB ADMIN ACCESS]` |
| **Razorpay & Google Play** | `com.selxo.salesarmy` (`build.gradle.kts:42`) | `[CLIENT + DEV ACTION]` — Configure live `rzp_live_*` webhook & production `.jks` keystore. |

---

## 5. Verified Operations, Deployments & Pre-Launch Backlog

```powershell
# Re-deploy Cloudflare Website or Admin Panel after future edits:
cd sales_army\apps\website
npx wrangler deploy

cd sales_army\apps\web-admin
npx wrangler deploy

# Run Web Admin tests (74 / 74 passing):
cd sales_army
node --test apps/web-admin/test/*.test.mjs apps/web-admin/test/checkout.test.js apps/web-admin/test/security.test.js apps/web-admin/test/production_worker.test.js

# Rebuild Android APK for icmxbfdqfukssgqyhvkh + https://cms.salesarmy.in (REQUIRED!):
cd sales_army\apps\mobile
powershell -ExecutionPolicy Bypass -File .\build_apk.ps1
```

### Remaining Pre-Launch Items
1. **[HIGH] Enable Google OAuth Provider in Supabase & Production `.jks` Signing:** Deep link `io.supabase.salesarmy://login-callback` is pushed to Supabase (`icmxbfdqfukssgqyhvkh`) and baked into the rebuilt `app-release.apk`. Add the Google Cloud Console **Web application** Client ID + Client Secret under **Supabase -> Authentication -> Sign In / Providers -> Google** (Authorized redirect URI: `https://icmxbfdqfukssgqyhvkh.supabase.co/auth/v1/callback`). Also replace the debug signing fallback in `apps/mobile/android/app/build.gradle.kts:42` with a production `.jks` keystore before Play Store upload.
2. **[HIGH] Razorpay Live Webhook & Token Rotation:** Configure Razorpay webhook `https://cms.salesarmy.in/api/checkout/webhook` (`payment_link.paid`), upload `RAZORPAY_WEBHOOK_SECRET` via `wrangler secret put` / Admin Gateway Configuration, verify **Allow test plan activation** is OFF, and rotate any temporary Cloudflare API token or legacy GitHub PAT in `.git/config`.
3. **[MEDIUM] Fix Duplicate `#printerOrdersTableBody` DOM ID & `legal.html`:** Remove duplicate `id="printerOrdersTableBody"` in `apps/web-admin/index.html:1858 & :1963` and update placeholder company metadata / `@salesarmy.saas` emails in `apps/web-admin/legal.html:481-489` to match `salesarmy.in`.
