# FIXGAD Phase 2.1 Test Harness Review

## Scope and safety

This review is limited to test infrastructure and documentation. No migration was executed,
no database reset was run, no Docker or PostgreSQL software was installed, and no hosted
Supabase project was accessed.

Inspected:

- `supabase/migrations/001_foundation.sql`
- `supabase/migrations/002_schema.sql`
- `supabase/migrations/003_rls.sql`
- `supabase/migrations/004_lifecycle_rpc.sql`
- `supabase/seed/005_agadir_seed.sql`
- `supabase/migrations/006_storage_remediation.sql`
- `supabase/migrations/007_lifecycle_remediation.sql`
- `supabase/test-support/fixtures.sql`
- `supabase/tests/009_remediation_pgtap.sql`
- `supabase/tests/010_catalog_grants_pgtap.sql`
- `supabase/tests/011_lifecycle_pgtap.sql`
- `supabase/test-support/concurrency_offer_session_a.sql`
- `supabase/test-support/concurrency_offer_session_b.sql`
- `supabase/test-support/concurrency_commission_session_a.sql`
- `supabase/test-support/concurrency_commission_session_b.sql`
- `supabase/config.toml`

## Proposed test-infrastructure changes

1. Move reusable fixtures and concurrency scripts outside `supabase/tests` so Supabase's
   automatic test runner does not execute them as independent pgTAP suites.
2. Wrap fixtures and assertions in one outer transaction.
3. Remove stale-offer false positives by reinstalling a submitted offer after rejection,
   then testing acceptance while the Hrayfi remains revoked.
4. Add positive cancellation and dual-party completion fixtures/assertions.
5. Add messages and explicit cross-customer conversation assertions.
6. Add direct review recipient/wrong-party assertions.
7. Add a real commission balance assertion and two-session settlement scripts.
8. Add a two-session offer acceptance script pair with exact commit/barrier instructions.
9. Add explicit grants and RLS-policy catalog assertions.
10. Add a disposable negative-test script for deliberate removal of selected protections.

## Legacy suite findings

- [phase2_rls_test.sql](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/phase2_rls_test.sql)
  declares 10 tests but supplies no independent fixture setup.
- Its Customer B row count at [phase2_rls_test.sql:35-40](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/phase2_rls_test.sql:35)
  can pass if no Customer B request exists, even without RLS.
- Its conversation-participant check at
  [phase2_rls_test.sql:94-104](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/phase2_rls_test.sql:94)
  can pass if no conflicting conversation fixtures exist.
- It should not be considered independent proof; use `009_remediation_pgtap.sql` plus explicit fixtures
  for runtime verification.

## Migration and fixture findings

### Critical

- **Test discovery hazard:** `fixtures.sql` and `concurrency.sql` are top-level files inside
  `supabase/tests` (the former fixtures and concurrency locations have been moved outside
  automatic test discovery).
  A Supabase pgTAP runner may execute every top-level `.sql` test, causing fixtures to run
  without a pgTAP plan and concurrency code to run as a standalone suite.

- **Fixture transaction hazard:** The suite includes fixtures before `begin` at
  [009_remediation_pgtap.sql:4-7](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:4).
  Fixture writes therefore occur outside the suite transaction and are not cleaned by the final
  rollback. This weakens repeatability.

### High

- **Stale-Hrayfi rejection test is a false positive:** The suite rejects the Hrayfi and verifies
  that submitted offers are withdrawn, then calls acceptance at
  [009_remediation_pgtap.sql:214-235](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:214).
  Because acceptance first selects an offer with `status='submitted'`, a withdrawn fixture can
  cause P0001 without exercising the approval/role check in
  [004_lifecycle_rpc.sql:281-318](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/004_lifecycle_rpc.sql:281).

- **Commission test is sequential, not concurrent:** It calls settlement twice in one SQL
  statement/assertion at
  [009_remediation_pgtap.sql:184-200](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:184).
  This proves only repeatability in the same transaction. It does not prove booking-row locking
  or concurrent wallet serialization.

- **Message isolation assertion has no message fixture:** The suite counts messages for Customer
  B at [009_remediation_pgtap.sql:22-30](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:22).
  The fixture currently inserts no `public.messages` row
  ([fixtures.sql](/C:/Users/hp/Documents/fixgad-APP/supabase/test-support/fixtures.sql)).
  The assertion can pass even if message RLS is missing.

- **Cancellation assertion is negative-only:** It rejects cancellation of an already completed
  booking at [009_remediation_pgtap.sql:246-253](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:246).
  It does not prove an authorized pending/confirmed/in-progress cancellation succeeds.

- **Review suite lacks direct wrong-recipient proof:** The suite tests duplicate and
  non-participant reviews, but does not insert a review with a valid reviewer and deliberately
  wrong `reviewee_id`. The direct RLS policy at
  [003_rls.sql:210-230](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/003_rls.sql:210)
  must be exercised independently of the SECURITY DEFINER RPC.

### Medium

- **Approved-Hrayfi fixture assertion is not a security boundary test:** The check at
  [009_remediation_pgtap.sql:81-91](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:81)
  proves fixture data exists. It does not attempt protected functionality by the unapproved role.

- **Commission test lacks wallet balance assertion:** It checks return value and ledger count,
  but not that the approved Hrayfi wallet changes exactly once. Add balance-before/balance-after
  and prohibit a second balance change.

- **Offer concurrency script is non-genuine:** replaced by
  [session A](/C:/Users/hp/Documents/fixgad-APP/supabase/test-support/concurrency_offer_session_a.sql)
  and [session B](/C:/Users/hp/Documents/fixgad-APP/supabase/test-support/concurrency_offer_session_b.sql).
  is a single-session rollback and does not coordinate two sessions or assert exactly one booking.

- **Storage delete/insert tests are missing:** The suite selects objects for four roles but does
  not test owner upload/delete or cross-customer upload/delete.

- **Anonymous Storage/table access is missing:** `anon` is not used as an explicit role.

- **Missing RLS/catalog coverage:** The suite does not assert policies/grants for bookings,
  conversations, participants, offers, reports, admin audit logs, Hrayfi service areas, or direct
  customer profile isolation.

- **No grant assertions for all lifecycle RPCs:** Only settlement, acceptance and cancellation are
  tested at [009_remediation_pgtap.sql:296-322](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql:296).
  Approval, rejection, create/publish/cancel request, offer withdrawal, confirmation, start,
  completion and review are not covered.

- **Fixture repeatability risk:** Fixture writes include `on conflict` but still update mutable
  rows. Running fixtures outside a transaction can leave previous test state, especially wallet
  balance, commission rows, offer status and booking status.

- **Supabase seed discovery:** `005_agadir_seed.sql` is in `supabase/seed`
  ([005_agadir_seed.sql](/C:/Users/hp/Documents/fixgad-APP/supabase/seed/005_agadir_seed.sql))
  and is configured with `sql_paths = ["./seed/005_agadir_seed.sql"]`
  ([config.toml:72-76](/C:/Users/hp/Documents/fixgad-APP/supabase/config.toml:72)).
  This is appropriate for db reset only if the CLI resolves the path relative to `supabase`;
  it is not a numbered migration directory entry.

- **PostgreSQL role switching:** `set local role service_role` requires `service_role` to exist
  and for the test connection role to have permission to SET ROLE. The suite may need to execute
  as postgres/superuser under local Supabase test database.

- **Auth fixture trigger interaction:** Directly inserting `auth.users` invokes
  `on_auth_user_created` at [002_schema.sql:427-431](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:427).
  Fixture inserts must tolerate trigger-created profiles, customer profiles, wallet accounts,
  roles and pending Hrayfi applications. Current `on conflict` handling is mostly compatible,
  but repeatability should be proven rather than assumed.

- **Storage fixture schema uncertainty:** `storage.objects.owner` is a version-sensitive Supabase
  column. The fixture storage insert is at [fixtures.sql:300-306](/C:/Users/hp/Documents/fixgad-APP/supabase/test-support/fixtures.sql:300)
  should verify actual local Supabase schema in a real test database. This assertion is currently
  runtime unverified.

- **Supabase test discovery uncertainty:** Top-level SQL files in `supabase/tests` may be discovered
  separately. This is an execution-harness issue until a real `supabase test db` run verifies
  discovery behavior.

## Fixture-to-migration verification

| Fixture table/operation | Migration requirement | Static result |
|---|---|---|
| `auth.users` insert | Trigger and Auth-local schema | Signature plausible, runtime unverified |
| `public.profiles` | [002_schema.sql:4-14](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:4) | Columns match |
| `public.customer_profiles` | [002_schema.sql:25-32](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:25) | Columns match |
| `public.user_roles` | [002_schema.sql:16-23](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:16), enum from 001 | Columns and role values match |
| `public.hrayfi_applications` | [002_schema.sql:34-45](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:34) | Columns match |
| `public.hrayfi_profiles` | [002_schema.sql:47-62](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:47) | Geography, radius and timestamp match |
| `public.hrayfi_service_areas` | [002_schema.sql:94-105](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:94) | Trade/category check only requires one; trade-only is valid |
| `public.service_requests` | [002_schema.sql:115-133](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:115) | Columns and constraints match |
| `public.offers` | [002_schema.sql:145-156](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:145) | Unique `(request_id, hrayfi_profile_id)` matches |
| `public.bookings` | [002_schema.sql:158-175](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:158) | Direct completed status plus no timestamps is allowed by schema |
| `public.conversations` | [002_schema.sql:177-181](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:177) | Columns match |
| `public.conversation_participants` | [002_schema.sql:183-188](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:183) | Columns match |
| `public.reviews` | [002_schema.sql:200-209](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:200) | Signature and unique reviewer match |
| `public.wallet_accounts` | [002_schema.sql:222-229](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql:222) | Balance update valid |
| `storage.buckets` / `storage.objects` | Migration 006 | Runtime/Supabase schema unverified |

## Assertion review

All 26 pgTAP assertion-producing calls are located in the suite. Raw rejection/review setup calls
are not TAP assertions and can abort the suite on unexpected errors.

| Assertion area | Verified statically | Genuine security proof |
|---|---|---|
| Customer cannot select Customer B request | Yes fixture existence required | Partial; also add direct offer, booking and conversation tests |
| Customer cannot read Customer B conversation messages | Yes RLS context syntax | **Weak** until message fixture is inserted |
| Customer cannot update request status | Yes privilege/policy intent | Partial; SQLSTATE depends on revoke and RLS |
| Customer cannot update profile status | Yes fixture owner | Partial; does not test all protected profile columns |
| Unapproved Hrayfi cannot submit offer | Yes fixture and RPC signature | Strong if request/area fixtures are eligible |
| Hrayfi cannot set approved_at | Yes protected column | Strong |
| Approved Hrayfi role fixture | Yes | Weak: fixture consistency, not positive protected operation |
| Owner Storage select | Yes object fixture | Unknown until Storage RLS executes |
| Other customer Storage select | Yes object fixture | Strong only if owner/other fixture and RLS are present |
| Unapproved Hrayfi Storage select | Yes | Strong only if eligibility function is also evaluated |
| Approved eligible Hrayfi Storage select | Yes | Strong for positive eligibility |
| Wallet balance update denied | Yes | Strong |
| Wallet ledger insert denied | Yes | Strong |
| Commission insert denied | Yes | Strong |
| Admin role insert denied | Yes | Strong |
| Repeated settlement same ID | Yes function signature | Weak: sequential only |
| Single commission ledger row | Yes | Partial: no balance assertion |
| Submitted offers withdrawn on rejection | Yes | Strong |
| Rejected Hrayfi stale acceptance | No | **Weak/false positive** until submitted offer is reintroduced |
| Completed booking cannot cancel | Yes | Strong negative |
| Duplicate review denied | Yes | Strong duplicate constraint |
| Nonparticipant review denied | Yes | Strong |
| Notification content update denied | Yes | Strong |
| Settlement not executable as authenticated | Yes | Strong |
| Offer acceptance executable | Yes catalog check | Partial; does not prove authorization |
| Cancellation executable | Yes catalog check | Partial; does not prove authorization |

## SQLSTATE and function-signature issues

- `submit_offer(uuid,numeric,text,timestamptz)`: the suite calls 3 arguments. The default fourth
  argument makes the call valid.
- `settle_booking_commission(uuid,numeric)` and `cancel_booking(uuid,text)` match.
- `reject_hrayfi_application(uuid,text)` matches.
- `create_review(uuid,integer,text)` matches.
- Direct protected-column UPDATEs should return `42501` because privilege or RLS denial.
- RPC authorization failures raise `P0001`.
- Unique review violation should raise `23505`.
- `throws_ok` with `null` expected message validates SQLSTATE only. This is appropriate for
  each security denial but should include exact message checks only for stable trusted RPC text.

## Genuine concurrency recommendations

### Offer acceptance

Session A:

```sql
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);
select public.accept_service_offer('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
-- keep transaction open
```

Session B, started while A is open:

```sql
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);
select public.accept_service_offer('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
```

Expected:

- A returns one booking ID.
- B blocks, then returns P0001 after A commits.
- Exactly one booking exists.
- Exactly one offer remains `accepted`; all others are `rejected`.

If B is run before A's transaction commits, it must block rather than create a second booking.

### Commission settlement

Start A and B as `service_role` with the same admin JWT subject:

```sql
begin;
set local role service_role;
select set_config('request.jwt.claim.sub', '55555555-5555-5555-5555-555555555555', true);
select public.settle_booking_commission(
  'cccccccc-cccc-cccc-cccc-ccccccccccc1',
  0.1000
);
-- keep transaction open
```

Expected:

- Both calls return the same commission ID.
- Exactly one commission row exists.
- Exactly one commission wallet transaction exists.
- Wallet balance changes exactly once.
- A second call in B is not an additional debit.

## Migration and seed execution

Execution order should be:

1. `001_foundation.sql`
2. `002_schema.sql`
3. `003_rls.sql`
4. `004_lifecycle_rpc.sql`
5. seed `005_agadir_seed.sql`
6. `006_storage_remediation.sql`
7. `007_lifecycle_remediation.sql`

Seed 005 must run after schema migrations and before fixture settlement tests. It is not a
numbered migration file in `supabase/migrations`, but a correctly configured seed path.

## Remaining runtime blockers

Runtime execution is UNKNOWN until:

- Docker or Podman is available and running.
- `supabase start` successfully creates the local Auth/Postgres/Storage stack.
- `supabase db reset` executes migrations 001-007 and seed 005.
- pgTAP is present and `supabase test db` discovers the suite.

No runtime PASS or FAIL for migration, RLS, pgTAP or concurrency behavior should be inferred
from this review.

## Corrections applied to test infrastructure

- Reusable fixtures and concurrency scripts were moved outside `supabase/tests`.
- The pgTAP suite now begins an outer transaction before including fixtures.
- The suite plan is corrected to 28 assertions.
- A private message fixture was added for cross-customer conversation proof.
- The stale-Hrayfi test now reinstalls a submitted offer after rejection, forcing acceptance
  to exercise the Hrayfi approval/role check instead of merely passing as an offer-status miss.
- Commission settlement now asserts the 960 MAD balance after a 40 MAD debit.
- A direct wrong-recipient review insert assertion was added.
- Separate two-session offer and commission scripts were added.
- The negative-protection script is
  [negative_protection_test.sql](/C:/Users/hp/Documents/fixgad-APP/supabase/test-support/negative_protection_test.sql).

## Final classification

| Area | Status |
|---|---|
| Static migration/fixture signature review | PASS |
| Fixture line/column enum/constraint match | PASS |
| 009 remediation assertion plan and 28-call count | PASS |
| 010 catalog/grant assertion plan and 19-call count | PASS |
| 011 lifecycle assertion plan and 8-call count | PASS |
| Fixture transaction isolation | PASS after correction |
| Top-level test discovery isolation | PASS after correction |
| Message RLS positive fixture | PASS after correction |
| Stale Hrayfi proof | PASS after correction |
| Commission sequential-only test | PASS after correction |
| Genuine two-session offer test | PASS static script, runtime UNVERIFIED |
| Genuine two-session commission test | PASS static script, runtime UNVERIFIED |
| Positive lifecycle/cancellation/completion | PASS static suite, runtime UNVERIFIED |
| Direct review recipient test | PASS after correction |
| Missing-RLS policy coverage | PASS static suite, runtime UNVERIFIED |
| Actual PostgreSQL execution | UNKNOWN |
| pgTAP execution | UNKNOWN |
| Supabase Storage execution | UNKNOWN |

Static repository typechecking remains separate from the database harness:

- `npm run typecheck` was executed and failed on pre-existing Phase 1
  [app/(customer)/requests.tsx:19](/C:/Users/hp/Documents/fixgad-APP/app/(customer)/requests.tsx:19)
  due to `string | undefined` being assigned to `SetStateAction<string | null>`.
- That frontend file was not modified.

## Exact next steps for real PostgreSQL testing

Only after an isolated Docker/Podman runtime is provided externally:

```powershell
npx supabase start
npx supabase db reset
npx supabase test db
```

The reset executes migrations and seed from the local project. It must not use `supabase link`,
`supabase db push`, or a hosted project URL.

Run the fixture-backed suite:

```powershell
npx supabase test db
```

Run each pair of concurrency scripts from separate local psql sessions:

```sql
\i supabase/test-support/concurrency_offer_session_a.sql
\i supabase/test-support/concurrency_offer_session_b.sql
```

And for commission settlement:

```sql
\i supabase/test-support/concurrency_commission_session_a.sql
\i supabase/test-support/concurrency_commission_session_b.sql
```

Run the negative-protection script only after a disposable reset:

```sql
\i supabase/test-support/negative_protection_test.sql
```

The real test should record migration output, pgTAP TAP lines, session A/B results, row counts,
wallet balance, commission count, and function privilege catalog output.
