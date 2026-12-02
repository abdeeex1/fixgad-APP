# FIXGAD Phase 2 Manual Supabase Setup

## Stop conditions

Do not run these steps until the migration SQL and architecture have been reviewed and approved.
Do not use the configured staging project if its owner has not approved database changes.
Do not apply migrations to production.

## 1. Prepare an approved test project

1. Obtain explicit approval for a disposable test/staging project.
2. Confirm PostGIS is permitted and available.
3. Create database/test roles and backups as required by project policy.
4. Confirm Supabase Auth is enabled.

## 2. Apply migrations manually

Run each file in a SQL editor as the database owner in this order:

1. `supabase/migrations/001_foundation.sql`
2. `supabase/migrations/002_schema.sql`
3. `supabase/migrations/003_rls.sql`
4. `supabase/migrations/004_lifecycle_rpc.sql`
5. `supabase/seed/005_agadir_seed.sql`

Inspect the SQL Editor result after every file. Do not continue after an error.

Seed static Agadir data only. Do not seed real users, applications, bookings, wallets, or balances.

## 3. Configure Auth redirects

Add the approved test web and native redirect URLs. Add no production URL:

- `http://localhost:8081/(auth)/confirm`
- `http://localhost:8081/(auth)/reset`
- `fixgad:///(auth)/confirm`
- `fixgad:///(auth)/reset`

Configure only links to the test project.

## 4. Create test users

Create three users in an isolated test project:

- Customer A
- Customer B
- Hrayfi applicant

Create an admin user only through a trusted Supabase administrator workflow. Never add an admin
role from the mobile app or browser.

After signup, verify:

- `profiles` contains the user
- `customer_profiles` contains the user
- `wallet_accounts` contains the user
- `user_roles` contains `customer`
- Hrayfi signup metadata creates a `pending` Hrayfi application but no Hrayfi role

## 5. Approve Hrayfi through the trusted RPC

Run only as an administrator/database role:

```sql
select public.approve_hrayfi_application(
  '<hrayfi_application_id>'
);
```

Verify:

- `hrayfi_applications.status = approved`
- `hrayfi_profiles.approved_at` is set
- `user_roles` contains `hrayfi`
- no client role update is possible

## 6. Run security tests

Review and run `supabase/tests/phase2_rls_test.sql` only in the disposable test project.

Test at minimum:

- Customer A cannot select or update Customer B requests.
- Customer B cannot select Customer A messages.
- Unapproved Hrayfi cannot submit offers or view nearby private requests.
- Approved Hrayfi outside 2/5/10 km cannot view or offer.
- Approved eligible Hrayfi can view only eligible open requests.
- Hrayfi cannot join or read an unrelated conversation.
- Ordinary customer cannot call approval RPCs.
- Ordinary client cannot update wallet balances.
- Ordinary client cannot insert commissions or wallet transactions.
- Ordinary client cannot update Hrayfi approval columns or roles.

## 7. Manual lifecycle test

1. Create an open service request as Customer A.
2. Add a photo.
3. Submit an eligible offer as the approved Hrayfi.
4. Accept the offer as Customer A.
5. Verify booking and authorized conversation creation.
6. Confirm and start the booking as Hrayfi.
7. Complete it with both party confirmations.
8. Add customer and Hrayfi reviews.
9. Do not test live money or payment integration.
10. Optionally test commission settlement only through an admin RPC and verify an appended ledger
    row.

## 8. Environment and release boundaries

Do not copy a service-role key into `.env.local`, Expo public variables, source, or Git history.
Use only the publishable/anon key in the mobile app.
