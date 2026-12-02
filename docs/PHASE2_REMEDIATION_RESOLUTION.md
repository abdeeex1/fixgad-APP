# Phase 2 SQL Remediation Resolution

## Resolution table

| Finding | Original severity | Resolution | Verification status |
|---|---|---|---|
| 1: helper functions reference tables created in migration 002 | Critical | Moved helper and trigger functions to migration 002 after table creation. | SQL artifact updated; executable clean-DB test not run because no PostgreSQL client/server is installed |
| 2: rejected Hrayfi stale offer | High | Reject RPC withdraws submitted offers; accept RPC verifies approval and active Hrayfi role. | SQL artifact updated; runtime test not run locally |
| 3: commission settlement repeated debit | High | Booking lock, settled-row check, wallet lock and partial unique ledger index. | SQL artifact updated; concurrency test not run locally |
| 4: direct lifecycle status update | High | Direct status column UPDATE revoked for customer and Hrayfi table roles. | SQL artifact updated; runtime privilege test not run locally |
| 5: private photo storage | High | Private bucket and storage.object insert/select/delete policies added. | SQL artifact updated; runtime storage test not run locally |
| 6: cancellation lifecycle incomplete | High | Added `cancel_booking` RPC for pending, confirmed and in-progress bookings. | SQL artifact updated; runtime test not run locally |
| 7: commission settlement grant | Medium | Settlement RPC revoked from public/anon/authenticated and granted only to `service_role` where present. | SQL artifact updated; runtime role test not run locally |
| 8: zero commission | Medium | Commission row remains; wallet debit and balance update run only for amount greater than zero. | SQL artifact updated; runtime test not run locally |
| 9: review recipient validation | Medium | Direct insert policy verifies booking counterpart; RPC chooses the opposite party. | SQL artifact updated; runtime test not run locally |
| 10: notification content updates | Medium | Notification UPDATE is column-restricted to `read_at`; RLS remains owner-only. | SQL artifact updated; runtime test not run locally |
| 11: eligible Hrayfi request/photo data exposure | Medium | Existing eligibility function remains; private storage policy additionally requires eligibility or ownership. | SQL artifact updated; runtime test not run locally |
| 12: profile status escalation | Medium | Direct profile `status` column UPDATE revoked from authenticated users. | SQL artifact updated; runtime test not run locally |
| 13: signup locale metadata | Medium | Trigger normalizes and validates locale metadata to ar/fr/en, with en fallback. | SQL artifact updated; runtime test not run locally |
| 14: offer conflict syntax concern | Medium | Retained explicit composite unique constraint and resubmission predicate; final parse/execute validation remains pending. | Runtime test not run locally |
| 15: trigger search_path | Low | `set_updated_at` now uses `public, pg_temp` and is moved after table creation. | SQL artifact updated |
| 16: helper function privileges | Low | Helper SECURITY DEFINER functions are revoked from public/anon and granted only where needed. | SQL artifact updated; runtime test not run locally |

## Remediation files

- [001 foundation migration](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/001_foundation.sql)
- [002 schema migration](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/002_schema.sql)
- [003 RLS migration](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/003_rls.sql)
- [004 lifecycle RPC migration](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/004_lifecycle_rpc.sql)
- [006 storage remediation](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/006_storage_remediation.sql)
- [007 lifecycle remediation](/C:/Users/hp/Documents/fixgad-APP/supabase/migrations/007_lifecycle_remediation.sql)
- [Updated pgTAP test matrix](/C:/Users/hp/Documents/fixgad-APP/supabase/tests/009_remediation_pgtap.sql)

## Test and runtime limitations

No `psql`, Docker or Podman is available in this environment. Therefore:

- Clean Supabase migration execution was not run.
- RLS isolation tests were not executed.
- Concurrent acceptance tests were not executed.
- Commission concurrency tests were not executed.
- Private Storage policy tests were not executed.
- Lifecycle and review runtime tests were not executed.

No SQL was applied and no remote project was contacted.
