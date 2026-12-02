begin;
\ir ../test-support/fixtures.sql
select plan(8);

-- Authorized cancellation
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select public.cancel_booking(
  'gggggggg-gggg-gggg-gggg-ggggggggggg1',
  'Customer cancellation fixture'
);

select is(
  (select status::text
   from public.bookings
   where id = 'gggggggg-gggg-gggg-gggg-ggggggggggg1'),
  'cancelled',
  'Customer can cancel a pending booking'
);

select is(
  (select status::text
   from public.service_requests
   where id = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1'),
  'cancelled',
  'Cancellation synchronizes request status'
);

-- Unauthorized cancellation
select set_config('request.jwt.claim.sub',
                  '22222222-2222-2222-2222-222222222222',
                  true);
select throws_ok(
  $$select public.cancel_booking(
      'gggggggg-gggg-gggg-gggg-ggggggggggg2',
      'Unauthorized cancellation'
    )$$,
  'P0001',
  null,
  'Non-participant cannot cancel a booking'
);

-- Confirm and start lifecycle
select set_config('request.jwt.claim.sub',
                  '44444444-4444-4444-4444-444444444444',
                  true);
select public.confirm_booking(
  'gggggggg-gggg-gggg-gggg-ggggggggggg2'
);

select is(
  (select status::text
   from public.bookings
   where id = 'gggggggg-gggg-gggg-gggg-ggggggggggg2'),
  'confirmed',
  'Assigned Hrayfi can confirm pending booking'
);

select public.start_booking(
  'gggggggg-gggg-gggg-gggg-ggggggggggg2'
);

select is(
  (select status::text
   from public.bookings
   where id = 'gggggggg-gggg-gggg-gggg-ggggggggggg2'),
  'in_progress',
  'Assigned Hrayfi can start confirmed booking'
);

-- Dual-party completion
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select public.complete_booking(
  'gggggggg-gggg-gggg-gggg-ggggggggggg3'
);

select is(
  (select status::text
   from public.bookings
   where id = 'gggggggg-gggg-gggg-gggg-ggggggggggg3'),
  'in_progress',
  'One-party completion does not complete booking'
);

select set_config('request.jwt.claim.sub',
                  '44444444-4444-4444-4444-444444444444',
                  true);
select public.complete_booking(
  'gggggggg-gggg-gggg-gggg-ggggggggggg3'
);

select is(
  (select status::text
   from public.bookings
   where id = 'gggggggg-gggg-gggg-gggg-ggggggggggg3'),
  'completed',
  'Second-party completion completes booking'
);

select is(
  (select status::text
   from public.service_requests
   where id = 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee3'),
  'completed',
  'Dual-party completion synchronizes request status'
);

select * from finish();
rollback;
