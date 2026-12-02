# FIXGAD Local Database Test Environment

## Prerequisites

The environment is local-only and must not be linked or pushed to a hosted project.

- Supabase CLI: `npx supabase`
- Docker Desktop or Podman, running locally
- PostgreSQL client is optional because Supabase CLI includes database tools
- pgTAP is provided by the local Supabase stack

No `SUPABASE_SERVICE_ROLE_KEY`, staging URL or production credential is needed.

## Exact local commands

Initialize or verify the local project:

```powershell
npx supabase init
npx supabase status
```

Start and reset the local stack:

```powershell
npm run db:start
npm run db:reset
npm run db:test
```

The PowerShell wrapper runs the same sequence:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/test-local-supabase.ps1
```

Stop the local stack:

```powershell
npm run db:stop
```

## Test assets

- `supabase/tests/fixtures.sql`: isolated fixture setup.
- `supabase/tests/009_remediation_pgtap.sql`: customer, Hrayfi, Storage, wallet, commission,
  lifecycle, review and function-grant tests.
- `supabase/tests/concurrency.sql`: one-session portion of a manual two-session offer acceptance
  concurrency check.

## Protection-removal test behavior

The pgTAP suite uses `throws_ok` for direct status changes, wallet changes, role escalation,
notification mutations, unapproved Hrayfi offers and unauthorized reviews. Removing each
protection makes the corresponding assertion fail.

The suite also verifies:

- One wallet commission transaction after repeated settlement.
- Same commission ID after repeated settlement.
- Rejected Hrayfi submitted offers are withdrawn.
- Rejected Hrayfi stale acceptance fails.

## Remote safety

Do not run `supabase link`, `supabase db push`, or any deploy command for this environment.
