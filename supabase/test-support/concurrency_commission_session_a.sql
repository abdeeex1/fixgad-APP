\set ON_ERROR_STOP on
begin;
set local role service_role;
select set_config('request.jwt.claim.sub',
                  '55555555-5555-5555-5555-555555555555',
                  true);
select public.settle_booking_commission(
  'cccccccc-cccc-cccc-cccc-ccccccccccc1',
  0.1000
);
-- Hold this transaction open. Run session B now, then COMMIT in this session.
