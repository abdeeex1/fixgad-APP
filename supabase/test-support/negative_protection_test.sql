-- Run only against a disposable reset database.
-- Each section deliberately removes one protection and verifies throws_ok fails.
-- The final rollback restores the database even if a test assertion fails.

begin;
\ir fixtures.sql
select plan(3);

drop policy if exists requests_customer_update on public.service_requests;
reset role;
update public.service_requests
set status = 'draft'
where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
create policy negative_request_status_update
on public.service_requests
for update
to authenticated
using (customer_id = auth.uid())
with check (customer_id = auth.uid());
grant update(status) on public.service_requests to authenticated;
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$update public.service_requests
    set status = 'completed'
    where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'$$,
  '42501',
  null,
  'Protection test: direct request status update must remain denied'
);

reset role;
grant update(status) on public.profiles to authenticated;
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);
select throws_ok(
  $$update public.profiles
    set status = 'suspended'
    where id = auth.uid()$$,
  '42501',
  null,
  'Protection test: direct profile status update must remain denied'
);

reset role;
grant execute on function public.settle_booking_commission(uuid,numeric)
  to authenticated;
set local role authenticated;
select set_config('request.jwt.claim.sub',
                  '55555555-5555-5555-5555-555555555555',
                  true);
select throws_ok(
  $$select public.settle_booking_commission(
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      0.1000
    )$$,
  '42501',
  null,
  'Protection test: authenticated commission settlement must remain denied'
);

select * from finish();
rollback;
