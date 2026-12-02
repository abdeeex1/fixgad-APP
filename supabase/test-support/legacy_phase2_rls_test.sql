-- FIXGAD Phase 2 RLS test matrix
-- Intended for a disposable test project with pgTAP. Replace fixture UUIDs below.
-- This file is not a migration and must not be applied by an automated migration runner.

begin;

select plan(10);

-- Replace these fixture UUIDs with real authenticated test users.
\set customer_a '11111111-1111-1111-1111-111111111111'
\set customer_b '22222222-2222-2222-2222-222222222222'
\set unapproved_hrayfi '33333333-3333-3333-3333-333333333333'
\set approved_hrayfi '44444444-4444-4444-4444-444444444444'

select ok(
  not exists (
    select 1
    from public.user_roles
    where profile_id = :'unapproved_hrayfi'::uuid
      and role = 'hrayfi'
  ),
  'unapproved applicant has no Hrayfi role'
);

select ok(
  exists (
    select 1
    from public.hrayfi_applications
    where profile_id = :'unapproved_hrayfi'::uuid
      and status = 'pending'
  ),
  'Hrayfi applicant remains pending'
);

select is(
  (select count(*)::integer
   from public.service_requests
   where customer_id = :'customer_b'::uuid),
  0,
  'customer isolation fixture is valid'
);

select throws_ok(
  $$update public.wallet_accounts
    set balance = 999999
    where profile_id = auth.uid()$$,
  '42501',
  null,
  'customer cannot directly update wallet balance'
);

select throws_ok(
  $$insert into public.wallet_transactions(
      wallet_account_id, type, amount, balance_after
    )
    values(auth.uid(), 'adjustment', 1, 1)$$,
  '42501',
  null,
  'customer cannot directly insert wallet transaction'
);

select throws_ok(
  $$insert into public.commissions(booking_id, amount, rate)
    values(gen_random_uuid(), 10, 0.1)$$,
  '42501',
  null,
  'customer cannot directly insert commission'
);

select throws_ok(
  $$update public.hrayfi_profiles
    set approved_at = now()
    where profile_id = auth.uid()$$,
  '42501',
  null,
  'Hrayfi cannot self-approve'
);

select throws_ok(
  $$insert into public.user_roles(profile_id, role)
    values(auth.uid(), 'admin')$$,
  '42501',
  null,
  'customer cannot grant admin role'
);

select throws_ok(
  $$select public.approve_hrayfi_application(gen_random_uuid())$$,
  'P0001',
  null,
  'customer cannot call approve RPC'
);

select ok(
  not exists (
    select 1
    from public.conversation_participants cp
    join public.conversations c on c.id = cp.conversation_id
    join public.bookings b on b.id = c.booking_id
    where cp.profile_id = :'approved_hrayfi'::uuid
      and b.customer_id <> cp.profile_id
      and b.hrayfi_profile_id <> cp.profile_id
  ),
  'approved Hrayfi is not in unrelated conversations'
);

select * from finish();
rollback;
