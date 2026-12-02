# FIXGAD Technical Audit Report

**Audit type:** Read-only repository review  
**Project found:** Expo Router / React Native / TypeScript with Supabase (not TanStack Start/Base44)  
**Audit boundary:** Static source and migration review. No database was queried or changed; no migrations were applied. Authentication, storage, and marketplace actions were not exercised against a live or local backend.

## 1. Executive summary

FIXGAD has a working project structure, Supabase session persistence configuration, customer/Hrayfi route groups, request and offer RPCs, row-level security, private verification storage, wallet tables, and an initial Hrayfi top-up flow. The backend contains useful protections, including database-owned roles, restricted client wallet writes, server-side approval checks, and transaction/refund uniqueness constraints.

It is **not ready to be treated as a fully functional production marketplace**:

1. **Migration 012 had a static ordering defect:** it created an RLS policy that referenced `wallet_topup_requests` before the table. The policy has been moved after table creation in local source; sequential migration application has not been tested.
2. Commission behavior does not match the stated business rule: the configured default is **10%**, not 5%; commission/free-job records are settled at offer acceptance rather than after completed work. Cancelled jobs do not consume the free-job allowance, which matches the stated rule; however, eligibility is counted at acceptance rather than successful completion.
3. Admin authorization is a single global `admin` role. Department isolation and granular roles are absent, allowing every admin-authorized function and policy to treat all admins alike.
4. Messaging, maps/location visualization, Hrayfi earnings, and a separate admin website are not implemented as usable end-to-end features. Some screens explicitly report these as unavailable.
5. Local validation is incomplete: Jest passed, but TypeScript, ESLint, and Expo export did not complete due to process/resource failures. Expo Doctor reported dependency-version drift and checks blocked by process spawning/network access.

**Follow-up status:** The initial audit findings on migration ordering, global admin scope, and Hrayfi settings disclosure have since been addressed in local source changes, including a new migration and focused pgTAP tests. Those changes have **not** been applied to any database, and the new SQL tests have not been run. Commission semantics and the missing admin/marketplace features remain open.

## 2. Application health and validation results

| Check | Result | Evidence / limitation |
|---|---|---|
| TypeScript | **Failed to complete** | `npm.cmd run typecheck` terminated with Node out-of-memory (`Zone Allocation failed`, exit 134), including a retry with a larger heap. No compiler diagnostics were produced. |
| ESLint | **Failed to complete** | `npm.cmd run lint` terminated abnormally (native process exit `-1073740791`; retry exit `-4094`). No lint report was produced. |
| Expo Doctor | **Partial / failed** | 15/20 checks passed; 5 reported failures. The Expo config schema check could not reach Expo API; several dependency-tree checks failed with `spawn UNKNOWN`. It reported expected/found mismatches: `expo` ~58.1.0/58.0.26, `expo-location` ~58.0.23/58.0.22, `expo-router` ~58.0.33/58.0.32, `expo-splash-screen` ~58.0.15/58.0.14, `jest-expo` ~58.0.16/58.0.15. |
| Jest | **Passed** | `npm.cmd test -- --runInBand`: 2 suites, 4 tests passed. These are unit-level i18n and environment tests, not marketplace/security workflow tests. |
| Expo web export/build | **Failed to complete** | `npx expo export --platform web` terminated abnormally with native process exit `-1073740791`; no build result was generated. |
| Imports / dependencies | **Partially inspected** | Package dependencies cover the external imports inspected. TypeScript/ESLint did not finish, so a complete broken-import or missing-dependency check is **unverified**. |
| Routes | **Static inspection only** | Expo Router has customer, Hrayfi, auth, and root routes. No `app/admin` route exists. Typed-route/build validation did not complete. |
| Auth, storage, RLS, marketplace workflows | **Not runtime-tested** | No Supabase instance or test account was exercised. |

### Exact validation commands

Run from the repository root in Windows PowerShell; `npm.cmd` avoids PowerShell's `npm.ps1` execution-policy issue:

```powershell
npm.cmd run typecheck
npm.cmd run lint
npm.cmd test -- --runInBand
npx.cmd --yes expo-doctor
npx.cmd expo install --check
npx.cmd expo export --platform web
```

For database validation, use a **disposable local Supabase environment only**. `db reset` applies migrations and resets local data; do not point it at production:

```powershell
npx.cmd supabase start
npx.cmd supabase db reset
npx.cmd supabase test db
npx.cmd supabase stop
```

The local migration reset should be attempted only after reviewing the migration-order failure identified below. The commands above were not all successful in this audit; see the result table.

## 3. Security and financial findings

The following table records vulnerabilities found in the pre-fix baseline. Follow-up fixes are staged in repository source only; database state remains unchanged and the fixes are unverified until the new migration and pgTAP suite run successfully.

| # | Severity | File | Lines | Vulnerability | Confidence |
|---|----------|------|-------|---------------|------------|
| 1 | 🟠 HIGH | `supabase/migrations/010_hrayfi_id_verification.sql` | 201-208, 300-372; `supabase/migrations/001_foundation.sql:8` | Identity-document reads and approval operations are authorized by the single global `admin` role. There is no verification-officer role or department boundary, so any admin account can access CIN documents and approve Hrayfi applications. | 9/10 |
| 2 | 🟡 MEDIUM | `supabase/migrations/012_customer_onboarding_and_wallet_topups.sql` | 68-86, 96-120 | The settings row contains `finance_email` and full beneficiary/payment settings. Its read policy allows every approved Hrayfi when top-ups are enabled (and users with a pending top-up), not only the fields needed for payment or authorized finance staff. | 8/10 |

### Positive security controls observed

- The role enum is limited to `customer`, `hrayfi`, and `admin`; `user_roles` writes are revoked from regular authenticated clients (`supabase/migrations/001_foundation.sql:8`; `supabase/migrations/003_rls.sql:321-324`).
- Client writes to wallet accounts, wallet transactions, commissions, and audit logs are revoked (`supabase/migrations/003_rls.sql:321-326`).
- Hrayfi approval checks `is_admin()` in the database, requires both CIN sides, writes the Hrayfi role server-side, and records an audit event (`supabase/migrations/010_hrayfi_id_verification.sql:291-372`).
- Offer insertion is restricted to the authenticated approved Hrayfi and eligible requests (`supabase/migrations/003_rls.sql:168-183`).
- Booking lifecycle and commission changes are implemented through database functions; booking and refund uniqueness constraints exist (`supabase/migrations/002_schema.sql:158-208`; `supabase/migrations/011_wallet_commission_on_acceptance.sql:72-73`).

These are source-level findings, not proof that the deployed database has these exact migrations or policies.

## 4. Broken or incomplete functionality

### Migration ordering: top-up schema (patched in source; not applied)

The baseline `wallet_topup_settings_public_read` policy referenced `public.wallet_topup_requests` before that table was created. The policy is now created after the request table in `supabase/migrations/012_customer_onboarding_and_wallet_topups.sql`; its interim read predicate is fail-closed. The order and full migration have not been run against PostgreSQL.

### Commission and free-job accounting

- The commission setting defaults to `0.1000` (10%) in migration 011 lines 3-10; migration 004 also defaults its commission parameter to 10% at line 579. This conflicts with the requested 5%.
- `accept_service_offer` calculates and records the commission during acceptance (`supabase/migrations/011_wallet_commission_on_acceptance.sql:150-190`), not on successful completion.
- The “first two free jobs” count is based on settled commission rows (lines 150-159). Since acceptance settles the row and cancellation voids a free one (lines 247-331), the allowance is acceptance/cancellation-based rather than completed-job-based.
- The wallet UI's “free accepted jobs” count uses settled free commissions (`app/(hrayfi)/wallet.tsx:91-103`), so it reflects the same acceptance semantics.
- Cancelled jobs are excluded from the allowance, matching the stated rule that cancelled/incomplete/disputed jobs do not consume a free job; this audit does not classify that behavior as a vulnerability.

### Top-up ledger and review workflow

- Top-up approval inserts the ledger row with type `adjustment`, not `topup` (`supabase/migrations/012_customer_onboarding_and_wallet_topups.sql:336-350`), despite migration 013 adding a top-up-specific unique reference index. This misclassifies purchased credits and weakens reporting/reconciliation.
- Top-up settings default to `enabled = false` and beneficiary fields are nullable (`supabase/migrations/012_customer_onboarding_and_wallet_topups.sql:68-91`). No finance/admin UI or owner settings interface exists in the route tree, so enabling and configuring the flow is not available in this repository.
- No bank details are configured in the source. The UI can display beneficiary details only if populated (`app/(hrayfi)/wallet.tsx:143-160, 358-379`).
- There is no admin website (`app/admin` is absent), no `supabase/functions` directory, and no configured admin review screen. The approval RPC checks admin and request status but cannot independently verify a bank transfer (`supabase/migrations/012_customer_onboarding_and_wallet_topups.sql:289-390`). Manual bank reconciliation therefore remains an operational step, not an integrated verification.
- Top-up notifications are inserted into the database for the requester (`supabase/migrations/012_customer_onboarding_and_wallet_topups.sql:203-219, 360-381`); no admin in-app queue or confirmed finance email delivery is implemented.
- The prior settings policy exposed the full settings row to approved Hrayfis. The new migration replaces this with a sanitized settings RPC: payment details are returned only for the authenticated Hrayfi's pending request, and `finance_email` is omitted (`supabase/migrations/014_admin_department_access.sql`).

### Marketplace screens and data consistency

- Customer and Hrayfi map screens are placeholders and explicitly report location/map unavailability (`app/(customer)/home.tsx:33-50`, `app/(customer)/map.tsx:8-24`, `app/(hrayfi)/map.tsx:8-24`).
- Customer messaging states booking-specific messaging is not enabled (`app/(customer)/messages.tsx:9-20`); Hrayfi messaging is hard-coded as unavailable in English (`app/(hrayfi)/messages.tsx:8-17`).
- Hrayfi availability is component-local React state, not persisted (`app/(hrayfi)/dashboard.tsx:9-25`). The screen also reports wallet/earnings data unavailable (`app/(hrayfi)/dashboard.tsx:31-38`; `src/i18n/index.ts:130`).
- The customer requests list can accept offers, but no customer booking detail/tracking route is present in the route tree. The database has simpler confirm/start/complete RPCs (`supabase/migrations/004_lifecycle_rpc.sql:375-523`); the requested “on the way / arrived / work started / completed / customer confirmation or dispute” lifecycle is not represented as a complete UI workflow.
- Request creation persists the request before uploading photos. A photo read/upload/metadata failure returns an unavailable result without rolling back or deleting the request or already-uploaded photos (`src/services/marketplace.ts:188-248`). This can leave a partially created request while the UI reports failure.
- The customer avatar uses a fixed storage path with `upsert: true` (`app/(customer)/onboarding.tsx:87-90`), but migration 012 defines only select and insert policies for that bucket (`supabase/migrations/012_customer_onboarding_and_wallet_topups.sql:22-34`). Replacing an existing avatar may fail because the update policy required by upsert is absent in this migration.

### Authentication and roles

- Supabase auth is configured with persisted sessions, token refresh, SecureStore on native, and localStorage on web (`src/services/supabase.ts:7-35`). This supports persistence by design, but registration/login/session restoration were not exercised.
- Registration currently hard-codes `account_role: 'customer'` in auth metadata and does not use the `accountRole` argument (`src/context/AuthContext.tsx:139-164`). This correctly prevents a new account from self-assigning Hrayfi status, but the UI's stored initial-role state does not affect backend role metadata.
- Local Supabase config disables email confirmation (`supabase/config.toml:226-233`) and allows only the configured localhost URL and redirect entry (`supabase/config.toml:160-169`). Production redirect, email confirmation, and password recovery behavior remain unverified.
- Department roles (Owner, Finance, Verification, Support, Technical, etc.) and granular permissions do not exist. Current `is_admin()` treats every row with role `admin` as globally privileged (`supabase/migrations/001_foundation.sql:8`; `supabase/migrations/002_schema.sql:335-347`). This does not meet department isolation.

## 5. Missing intended features

- Independent, secure FIXGAD admin website and separate admin login/dashboard.
- Department-scoped administrative roles, granular permissions, secure invitation/revocation, and admin MFA.
- Complete admin-side Hrayfi verification queue, evidence requests, video-call scheduling/outcomes, rejection/suspension reasons, and verification audit UI.
- Finance settings and review workflow, finance-only access to receipts, bank-confirmation records, and receipt review actions. Approval/rejection/re-request actions are not available through a UI in this repository.
- Booking tracking screens, full lifecycle notifications, dispute resolution, and a functioning in-app chat.
- Real map rendering and visible customer/provider locations.
- Persisted Hrayfi availability, complete earnings/commission history, and completed-job reporting.
- External email delivery configuration and confirmed delivery handling.
- Data retention/deletion workflow for identity documents, evidence, receipts, and user data. No repository implementation of account deletion or documented retention schedule was found during this audit.
- Tests for auth/session behavior, role escalation, RLS, migration ordering, wallet top-ups, commission allowance, photos, booking transitions, and storage policies.

## 6. Database migration and RLS status

### Migration inventory reviewed

The repository contains:

| Migration | Static review summary |
|---|---|
| `001_foundation.sql` | Core enums including global `admin`; auth/profile role foundation. |
| `002_schema.sql` | Marketplace, booking, review, wallet, ledger, notification, and audit tables; constraints/triggers and role helper functions. |
| `003_rls.sql` | RLS enabled for core tables; restrictive grants and protected status/wallet/role columns. |
| `004_lifecycle_rpc.sql` | Admin review and service-request/offer/booking/review lifecycle RPCs. |
| `005` | **No migration file present.** A numbering gap is not by itself a migration failure. |
| `006_storage_remediation.sql` | Storage policy remediation. |
| `007_lifecycle_remediation.sql` | Lifecycle privilege/constraint remediation. |
| `008_phase4_marketplace_core.sql` | Marketplace core additions. |
| `009_darija_defaults.sql` | Darija locale/default updates. |
| `010_hrayfi_id_verification.sql` | Private verification documents and application approval RPC. |
| `011_wallet_commission_on_acceptance.sql` | Commission-on-acceptance and free-job logic; 10% default. |
| `012_customer_onboarding_and_wallet_topups.sql` | Customer onboarding and top-ups; ordering defect fixed in local source by creating the policy after the referenced table. |
| `013_wallet_topup_enum.sql` | Adds top-up ledger enum/index support. |
| `014_admin_department_access.sql` | Adds department role assignments, maps existing global admins to Owner, narrows verification/finance access, and provides sanitized Hrayfi top-up settings. Not applied or tested. |

No migrations were applied, and no live or local migration history was queried. Therefore, the **deployed database version and actual policy state are unknown**. The migration 012 ordering defect has been corrected in source; verify the full migration sequence only against a disposable local database.

### RLS summary

RLS is enabled on core marketplace, financial, and verification tables in migration 003. User roles and wallet writes are protected by database grants. Hrayfi eligibility and request visibility are checked by database predicates/RPCs. Migration 014 narrows verification and finance access using department roles, with existing admins mapped to Owner; these protections remain staged and require database validation.

Key remaining gaps are incomplete role-specific permissions for all departments, no admin UI, and the lack of runtime policy tests. No claim is made about production RLS, storage bucket settings, or whether the deployed database has applied any specific migration.

## 7. Prioritized remediation roadmap

1. **P0 — Validate migration reproducibility.** Test migrations 001 through 014 on a disposable local Supabase database and record the applied migration state. Migration 012 ordering and initial verification/finance role boundaries are fixed in source but unverified.
2. **P0 — Complete least-privilege admin roles.** Migration 014 adds the role table and scoped checks for verification and finance, preserving existing admins as Owners. Add and test the remaining required per-operation permission matrix and admin UI before assigning non-Owner roles.
3. **P1 — Correct wallet/commission business rules.** Decide whether commission is reserved at acceptance and charged at completion; implement the agreed 5% rate; count the first two successfully completed jobs per Hrayfi; preserve allowance on cancellation; and ledger top-ups using the `topup` transaction type with idempotent tests.
4. **P1 — Finish secure top-up operations.** Add owner-controlled settings and finance review UI, restrict payment data exposure, record independent bank verification and reviewer identity, and test amount/reference mismatch, duplicate approval, rejection, and receipt privacy.
5. **P1 — Complete marketplace workflows.** Persist availability; implement maps/location, booking tracking, messaging, customer confirmation/dispute, status notifications, and booking-based review flows.
6. **P2 — Make uploads transactional/recoverable.** Avoid leaving partially created requests and orphaned photos after upload failures; add an appropriate avatar update policy or use versioned paths.
7. **P2 — Add automated tests.** Cover auth persistence and redirects, customer privilege escalation, pending/approved/suspended Hrayfi permissions, admin departmental isolation, RLS/storage boundaries, wallet ledger idempotency, commissions, booking transitions, and top-up cases.
8. **P2 — Establish privacy operations.** Define retention/deletion rules for CIN documents, evidence, receipts, and account data, then implement auditable deletion/anonymization and validate applicable Moroccan privacy obligations with qualified counsel.
9. **P3 — Stabilize CI diagnostics.** Re-run TypeScript, lint, Expo Doctor, and export in a supported environment with adequate memory and network; reconcile Expo SDK package versions only after confirming the supported SDK release set.

## 8. Scope and limitations

- This was a repository/source audit, not a penetration test.
- No live Supabase project, credentials, database rows, storage objects, or production logs were inspected.
- No user registration, login, reset email, camera upload, offer acceptance, booking, wallet, or admin action was performed end-to-end.
- The audit phase made no database changes. The approved follow-up added source changes in migrations 012 and 014, the Hrayfi wallet settings read path, and focused pgTAP tests. No migration was applied.
