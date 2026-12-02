-- FIXGAD remediation pgTAP suite
-- Run locally after migrations 001-007 and seed 005.

begin;
\ir ../test-support/fixtures.sql
select plan(28);

-- Customer isolation
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select is(
  (select count(*)::integer
   from public.service_requests
   where customer_id = '22222222-2222-2222-2222-222222222222'),
  0,
  'Customer A cannot select Customer B requests'
);

select set_config('request.jwt.claim.sub',
                  '22222222-2222-2222-2222-222222222222',
                  true);
select is(
  (select count(*)::integer
   from public.messages
   where conversation_id = 'dddddddd-dddd-dddd-dddd-ddddddddddd1'),
  0,
  'Customer B cannot read Customer A conversation messages'
);

select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$update public.service_requests
    set status = 'completed'
    where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'$$,
  '42501',
  null,
  'Customer cannot directly change request status'
);

select throws_ok(
  $$update public.profiles
    set status = 'suspended'
    where id = auth.uid()$$,
  '42501',
  null,
  'Customer cannot directly change profile status'
);

-- Hrayfi approval
select set_config('request.jwt.claim.sub',
                  '33333333-3333-3333-3333-333333333333',
                  true);
select throws_ok(
  $$select public.submit_offer(
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
      100,
      'test'
    )$$,
  'P0001',
  null,
  'Unapproved Hrayfi cannot submit an offer'
);

select throws_ok(
  $$update public.hrayfi_profiles
    set approved_at = now()
    where profile_id = auth.uid()$$,
  '42501',
  null,
  'Hrayfi cannot self-approve'
);

select set_config('request.jwt.claim.sub',
                  '44444444-4444-4444-4444-444444444444',
                  true);
select ok(
  exists (
    select 1
    from public.hrayfi_profiles hp
    join public.user_roles ur on ur.profile_id = hp.profile_id
    where hp.profile_id = auth.uid()
      and hp.approved_at is not null
      and ur.role = 'hrayfi'
  ),
  'Approved Hrayfi has profile approval and role'
);

-- Private Storage access
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select ok(
  exists (
    select 1
    from storage.objects
    where bucket_id = 'customer-request-photos'
      and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/fixture.jpg'
  ),
  'Owning customer can select private photo object'
);

select set_config('request.jwt.claim.sub',
                  '22222222-2222-2222-2222-222222222222',
                  true);
select is(
  (select count(*)::integer
   from storage.objects
   where bucket_id = 'customer-request-photos'
     and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/fixture.jpg'),
  0,
  'Another customer cannot select private photo object'
);

select set_config('request.jwt.claim.sub',
                  '33333333-3333-3333-3333-333333333333',
                  true);
select is(
  (select count(*)::integer
   from storage.objects
   where bucket_id = 'customer-request-photos'
     and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/fixture.jpg'),
  0,
  'Unapproved Hrayfi cannot select private photo object'
);

select set_config('request.jwt.claim.sub',
                  '44444444-4444-4444-4444-444444444444',
                  true);
select ok(
  exists (
    select 1
    from storage.objects
    where bucket_id = 'customer-request-photos'
      and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/fixture.jpg'
  ),
  'Eligible approved Hrayfi can select private photo object'
);

-- Wallet and role manipulation
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$update public.wallet_accounts
    set balance = 999999
    where profile_id = auth.uid()$$,
  '42501',
  null,
  'Customer cannot change wallet balance'
);

select throws_ok(
  $$insert into public.wallet_transactions(
      wallet_account_id, type, amount, balance_after
    )
    values(auth.uid(), 'adjustment', 1, 1)$$,
  '42501',
  null,
  'Customer cannot insert wallet transaction'
);

select throws_ok(
  $$insert into public.commissions(booking_id, amount, rate)
    values(gen_random_uuid(), 10, 0.1)$$,
  '42501',
  null,
  'Customer cannot insert commission'
);

select throws_ok(
  $$insert into public.user_roles(profile_id, role)
    values(auth.uid(), 'admin')$$,
  '42501',
  null,
  'Customer cannot grant admin role'
);

-- Commission idempotency
set local role service_role;
select set_config('request.jwt.claim.sub',
                  '55555555-5555-5555-5555-555555555555',
                  true);
select is(
  (select public.settle_booking_commission(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      0.1000
    )),
  (select public.settle_booking_commission(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      0.1000
    )),
  'Repeated commission settlement returns the same commission'
);

select is(
  (select count(*)::integer
   from public.wallet_transactions
   where booking_id = 'cccccccc-cccc-cccc-cccc-ccccccccccc1'
     and type = 'commission'),
  1,
  'Commission settlement creates exactly one wallet transaction'
);

select is(
  (select balance::integer
   from public.wallet_accounts
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  960,
  'Commission settlement changes Hrayfi wallet balance exactly once'
);

-- Rejected Hrayfi stale-offer protection
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '55555555-5555-5555-5555-555555555555',
                  true);
select public.reject_hrayfi_application(
  (select id from public.hrayfi_applications
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  'Test rejection'
);

select ok(
  not exists (
    select 1
    from public.offers
    where hrayfi_profile_id = '44444444-4444-4444-4444-444444444444'
      and status = 'submitted'
  ),
  'Rejecting Hrayfi withdraws submitted offers'
);

set local role postgres;
update public.offers
set status = 'submitted', updated_at = now()
where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';

set local role authenticated;

select set_config('request.jwt.claim.sub',
                  '44444444-4444-4444-4444-444444444444',
                  true);
select throws_ok(
  $$select public.accept_service_offer(
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'
    )$$,
  'P0001',
  null,
  'Rejected Hrayfi cannot be accepted through stale offer'
);

-- Cancellation and completion
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$select public.cancel_booking(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      'Completed booking cancellation'
    )$$,
  'P0001',
  null,
  'Completed booking cannot be cancelled'
);

-- Review authorization
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$insert into public.reviews(
      booking_id, reviewer_id, reviewee_id, rating
    )
    values(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      auth.uid(),
      '22222222-2222-2222-2222-222222222222',
      5
    )$$,
  '42501',
  null,
  'Direct review insert cannot name a wrong review recipient'
);

select throws_ok(
  $$select public.create_review(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      5,
      'Duplicate review'
    )$$,
  '23505',
  null,
  'Duplicate review is rejected'
);

select set_config('request.jwt.claim.sub',
                  '22222222-2222-2222-2222-222222222222',
                  true);
select throws_ok(
  $$select public.create_review(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      5,
      'Unauthorized review'
    )$$,
  'P0001',
  null,
  'Non-participant cannot review booking'
);

-- Notifications
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$update public.notifications
    set body = 'forged'
    where profile_id = auth.uid()$$,
  '42501',
  null,
  'Customer cannot modify notification content'
);

-- Function grants
set local role authenticated;
select ok(
  not has_function_privilege(
    'authenticated',
    'public.settle_booking_commission(uuid,numeric)',
    'EXECUTE'
  ),
  'Authenticated role cannot execute commission settlement'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.accept_service_offer(uuid)',
    'EXECUTE'
  ),
  'Authenticated role can execute offer acceptance'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.cancel_booking(uuid,text)',
    'EXECUTE'
  ),
  'Authenticated role can execute booking cancellation'
);

select * from finish();
rollback;
