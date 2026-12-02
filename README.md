# FIXGAD

FIXGAD is a Morocco-focused home and local-services marketplace in development. The product is designed to connect customers who need a service with independent Hrayfi (craftspeople and service providers) who can apply, be reviewed, and receive eligible job requests.

**Repository:** [abdeeex1/fixgad-APP](https://github.com/abdeeex1/fixgad-APP)  
**Mobile app:** Expo SDK 58 · React Native 0.88 · Expo Router · TypeScript  
**Backend:** Supabase (Auth, Postgres, Row Level Security, Storage, and database RPCs)  
**Primary product language:** Moroccan Darija / Arabic, with French and English support.

> **Development status:** Active prototype / integration work. The repository contains real app screens, Supabase client integration, marketplace service code, and database migration files. This README does not claim that every journey is complete, that the migrations have been applied to a live project, or that the app is production-ready.

## Product concept

FIXGAD is intended to support two experiences in one mobile app:

- **Customer:** discover services, submit a job request with details, photos and location, receive Hrayfi offers, compare offers, and manage the resulting booking.
- **Hrayfi:** apply to provide services, submit verification documents, wait for approval, discover eligible nearby requests, send offers, and manage wallet/credit-related workflows.

Hrayfi access is intended to be approval-based. Selecting Hrayfi during onboarding or submitting an application must not grant provider permissions. Authorization must be enforced by Supabase policies and trusted database functions, not by client-side UI state.

## What's in this repository

### Mobile application

- Expo Router application with public/authentication, customer, and Hrayfi route groups.
- Shared Supabase client and authentication context.
- Login, registration, email confirmation, password recovery, and password reset screens.
- Customer and Hrayfi navigation areas.
- Arabic, French, and English localization foundation, including RTL/LTR handling.
- Shared UI components, theme tokens, and app assets.
- Expo location and image-picker integrations used by request/application flows.

### Supabase and backend artifacts

The `supabase/` directory contains SQL migrations, seed data, and database test/support files. The committed migrations cover the evolving data model and security boundaries, including:

- Profiles, customer/Hrayfi roles, and application lifecycle.
- Row Level Security and lifecycle RPCs.
- Service categories, trades, service requests, and offers.
- Hrayfi identity/verification document metadata and private storage policies.
- Booking and marketplace lifecycle functions.
- Wallet accounts, commission handling, and wallet top-up request workflows.
- Department-scoped administrator roles and permission functions.

The mobile code includes service integrations for catalog/request/offer flows and verification-document uploads. The presence of a migration or client integration in Git does **not** prove that it has been applied successfully to a Supabase project or tested end to end.

### Admin

Database-level administrator roles and permission functions are present in the migrations. A separate, complete production-ready admin web dashboard is **not included in this mobile-app repository**. Do not treat database admin permissions as proof that the admin interface or all admin workflows are implemented.

## Current implementation boundaries

This is an honest snapshot of the repository, not a release certification:

| Area | Repository status |
|---|---|
| Expo app structure and navigation | Implemented foundation |
| Supabase client configuration | Implemented; requires environment configuration |
| Email/password authentication flows | Client integration present; verify against configured Supabase Auth settings |
| Arabic / French / English | Localization foundation present; full device-level RTL and translation QA remains necessary |
| Customer catalog and request integration | Service code and database RPC/migration artifacts present |
| Request photos and location | Expo permissions and upload/location integration present; test on real devices and the approved backend |
| Hrayfi application and verification | Application and document-upload integration present; review/approval operations require trusted backend/admin workflows |
| Offers and booking lifecycle | Database RPCs and some client integration present; full end-to-end UX and lifecycle QA remain |
| Messaging and notifications | Database structures exist; do not assume complete production chat/push-notification functionality |
| Wallet, commissions, and top-ups | Database workflows/migrations exist; verify configuration, UI coverage, and ledger behavior before real use |
| Separate admin web dashboard | Not included as a complete app in this repository |
| Store release readiness | Not yet established |

See [docs/PHASE3_INTEGRATION_STATUS.md](docs/PHASE3_INTEGRATION_STATUS.md), [docs/product/UX_AUDIT.md](docs/product/UX_AUDIT.md), and the Supabase migration/test directories for more detailed implementation notes. Some older phase documents may describe an earlier snapshot; compare them with the current source and migration files before relying on them.

## Requirements

- Node.js compatible with the installed Expo SDK 58 toolchain.
- npm.
- A Supabase project configured for the app, when testing backend-connected features.
- iOS Simulator / Android emulator, or a physical device with Expo Go or a development build as appropriate for the native modules being tested.

## Local setup

1. Clone the repository:

   ```bash
   git clone https://github.com/abdeeex1/fixgad-APP.git
   cd fixgad-APP
   ```

2. Install dependencies:

   ```bash
   npm install
   ```

3. Create your local environment file:

   ```bash
   cp .env.example .env.local
   ```

   On Windows PowerShell, use:

   ```powershell
   Copy-Item .env.example .env.local
   ```

4. Set the app's Supabase project URL and **publishable/anon client key** in `.env.local`:

   ```env
   EXPO_PUBLIC_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
   EXPO_PUBLIC_SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
   ```

   Use only the public client key in the Expo app. **Never** put a Supabase service-role key, database password, private API key, or other secret in an `EXPO_PUBLIC_*` variable or commit it to Git.

5. Start Expo:

   ```bash
   npm start
   ```

   Then follow the Expo CLI instructions to open the app on a simulator or device.

Supabase-backed features require the matching database schema, policies, storage buckets, RPCs, and Auth redirect configuration. An environment file alone does not configure the backend.

## Useful commands

| Command | Purpose |
|---|---|
| `npm start` | Start Expo development server |
| `npm run android` | Start on Android |
| `npm run ios` | Start on iOS |
| `npm run web` | Start the web target |
| `npm run typecheck` | Run TypeScript type checking |
| `npm run lint` | Run ESLint |
| `npm test` | Run Jest tests |
| `npm run export` | Export the web target |
| `npm run db:start` | Start local Supabase services |
| `npm run db:stop` | Stop local Supabase services |
| `npm run db:reset` | Reset the local Supabase database |
| `npm run db:test` | Run Supabase database tests |

## Database and deployment safety

- Review every migration and its dependencies before applying it.
- Apply migrations first to a disposable local/test project, then to an explicitly approved staging project.
- Do not apply migrations to production simply because the SQL files exist in this repository.
- Run the database tests and manually verify customer isolation, Hrayfi approval, request eligibility, offer acceptance, booking lifecycle, document privacy, wallet ledger integrity, and administrator permissions.
- Never create an administrator by trusting client-side metadata or a mobile UI action. Use a trusted owner-controlled workflow.
- Do not commit `.env.local`, service-role keys, database passwords, real identity documents, customer data, or production exports.

## App-store readiness

The project is not represented as approved by Apple or Google. Before submission, complete device testing, privacy disclosures, account deletion requirements, permission-purpose explanations, secure handling of identity documents and location, support/contact details, content and moderation flows, store metadata, and all applicable Apple App Store and Google Play policies. Verify current platform requirements at release time.

## Project structure

```text
app/                 Expo Router routes (auth, customer, Hrayfi)
assets/              App images and fonts
src/components/      Shared UI components
src/config/           Runtime configuration
src/context/          Authentication and language context
src/i18n/             Arabic, French, and English resources
src/services/         Supabase, marketplace, and verification services
src/theme/            Design tokens
supabase/migrations/  Database schema, policies, and RPC migrations
supabase/seed/        Development seed data
supabase/tests/       Database tests
docs/                 Architecture, integration, and product notes
```

## Product principles

- Darija / Arabic is the primary customer-facing language; French and English are also supported.
- Customers and Hrayfis are independent marketplace participants, not employer and employee.
- Hrayfi verification and permissions must be controlled by trusted backend state.
- Customer and provider private data, identity documents, precise location, messages, and financial records must be protected by least-privilege access.
- Never display invented balances, fake offers, fabricated reviews, or sample financial activity as real data.

---

FIXGAD is under active development. Features should be described as available only after their complete user journey, backend behavior, security controls, and device behavior have been verified.
