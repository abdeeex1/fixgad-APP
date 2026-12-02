\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select public.accept_service_offer(
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1'
);
