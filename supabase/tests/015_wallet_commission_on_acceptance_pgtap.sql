begin;
\ir ../test-support/fixtures.sql

insert into public.service_requests(
  id, customer_id, category_id, trade_id, title, description, status,
  location, address_text, preferred_radius_meters
)
select
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
  '11111111-1111-1111-1111-111111111111',
  c.id,
  t.id,
  'Third acceptance credit test',
  'Wallet refund test request',
  'open',
  st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
  'Agadir credit test',
  5000
from public.categories c
join public.trades t on t.slug = 'electrician'
where c.slug = 'electrical';

insert into public.offers(
  id, request_id, hrayfi_profile_id, status, proposed_price
)
values
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
    '44444444-4444-4444-4444-444444444444',
    'submitted',
    400
  ),
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
    '44444444-4444-4444-4444-444444444444',
    'submitted',
    500
  );

select plan(14);
set local role authenticated;

select set_config(
  'request.jwt.claim.sub',
  '11111111-1111-1111-1111-111111111111',
  true
);
select public.accept_service_offer(
  'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1'
);

select is(
  (select free_job from public.commissions
   where booking_id = (
     select id from public.bookings
     where offer_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1'
   )),
  true,
  'The first accepted booking is commission-free'
);
select is(
  (select balance from public.wallet_accounts
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  1000.00::numeric,
  'The first free acceptance does not reduce credits'
);

select set_config(
  'request.jwt.claim.sub',
  '22222222-2222-2222-2222-222222222222',
  true
);
select public.accept_service_offer(
  'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2'
);

select is(
  (select count(*)::integer from public.commissions
   where free_job
     and booking_id in (
       select id from public.bookings
       where hrayfi_profile_id = '44444444-4444-4444-4444-444444444444'
     )),
  2,
  'The second accepted booking uses the last free-job allowance'
);

select set_config(
  'request.jwt.claim.sub',
  '11111111-1111-1111-1111-111111111111',
  true
);
select public.accept_service_offer(
  'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
);

select is(
  (select balance from public.wallet_accounts
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  950.00::numeric,
  'The third accepted booking charges the 10 percent commission'
);
select is(
  (select amount from public.wallet_transactions
   where booking_id = (
     select id from public.bookings
     where offer_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
   ) and type = 'commission'),
  -50.00::numeric,
  'The commission is recorded as a wallet debit'
);
select throws_ok(
  $$select public.accept_service_offer(
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
    )$$,
  'P0001',
  null,
  'The same accepted offer cannot charge the Hrayfi twice'
);
select is(
  (select balance from public.wallet_accounts
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  950.00::numeric,
  'A duplicate acceptance leaves the wallet unchanged'
);

select public.cancel_booking(
  (
    select id from public.bookings
    where offer_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
  ),
  'Cancellation refund test'
);

select is(
  (select balance from public.wallet_accounts
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  1000.00::numeric,
  'Cancelling the booking returns the commission credits once'
);
select is(
  (select amount from public.wallet_transactions
   where booking_id = (
     select id from public.bookings
     where offer_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
   ) and reference = 'booking_cancellation'),
  50.00::numeric,
  'The refund is recorded as a separate positive ledger entry'
);
select is(
  (select status from public.commissions
   where booking_id = (
     select id from public.bookings
     where offer_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3'
   )),
  'refunded',
  'The commission is marked refunded after cancellation'
);

select set_config(
  'request.jwt.claim.sub',
  '11111111-1111-1111-1111-111111111111',
  true
);
select throws_ok(
  $$select public.set_commission_rate(0.20)$$,
  'P0001',
  null,
  'A customer cannot change the commission rate'
);

select set_config(
  'request.jwt.claim.sub',
  '55555555-5555-5555-5555-555555555555',
  true
);
select lives_ok(
  $$select public.set_commission_rate(0.20)$$,
  'An administrator can update the commission rate'
);
select is(
  (select rate from public.commission_settings where id = 1),
  0.2000::numeric,
  'The configured rate is stored for future accepted bookings'
);
select ok(
  exists (
    select 1 from public.admin_audit_logs
    where action = 'set_commission_rate'
      and actor_id = '55555555-5555-5555-5555-555555555555'
  ),
  'Commission-rate changes are audited'
);

select * from finish();
rollback;
