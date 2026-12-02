# FIXGAD

FIXGAD is a foundation-stage Expo Router React Native application for customers and Hrayfi (artisans).

## Current scope

- Local mock/session authentication only
- Foundation-only customer and Hrayfi navigation
- Arabic, French, and English language support with RTL/LTR switching
- Supabase client prepared for an explicitly approved staging project
- No database tables, migrations, marketplace operations, balances, or production data changes

## Setup

1. Copy `.env.example` to `.env.local`.
2. Set `EXPO_PUBLIC_SUPABASE_ANON_KEY` to the staging project user-supplied key.
3. The staging URL is already recorded in `.env.example`: `https://jfrtsrkndvnxvrgtyvbd.supabase.co`
4. Run `npm install`.
5. Run `npm start`.

Supabase configuration is optional for local UI preview. Missing configuration is reported clearly in authentication screens.

## Phase 2 database review

Phase 2 SQL artifacts are under `supabase/` and are review-only:

- `supabase/migrations/001_foundation.sql`
- `supabase/migrations/002_schema.sql`
- `supabase/migrations/003_rls.sql`
- `supabase/migrations/004_lifecycle_rpc.sql`
- `supabase/seed/005_agadir_seed.sql`
- `supabase/tests/phase2_rls_test.sql`

Architecture and setup guides are in `docs/PHASE2_ARCHITECTURE.md`,
`docs/PHASE2_ERD.md`, and `docs/PHASE2_SUPABASE_SETUP.md`.

No migration has been applied. Do not apply SQL to production or an unapproved project.

## Scripts

- `npm start` - start Expo
- `npm run typecheck` - TypeScript validation
- `npm run lint` - ESLint validation
- `npm run format` - format app and source files
- `npm test` - run Jest foundation tests
- `npm run export` - export the web app

## Phase 3 frontend

The application is one Expo Router app with customer and Hrayfi experiences.
Hrayfi operational routes are gated by `hrayfiApproved`, and role changes never
create separate accounts or grant authorization.

Marketplace screens use typed integration boundaries. Request submission,
application approval, offers, bookings, messaging, location services,
availability, and wallet data remain unavailable until the approved backend
contracts are connected. See `docs/PHASE3_INTEGRATION_STATUS.md`.
