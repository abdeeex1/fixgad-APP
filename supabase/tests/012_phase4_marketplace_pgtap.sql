begin;
\ir ../test-support/fixtures.sql
select plan(5);

select ok(
  exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'offers'
      and column_name = 'estimated_arrival_at'
  ),
  'Offers support an estimated arrival timestamp'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.submit_offer(uuid,numeric,text,timestamptz,timestamptz)',
    'EXECUTE'
  ),
  'Authenticated users can execute the Phase 4 offer RPC'
);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '33333333-3333-3333-3333-333333333333',
  true
);
select throws_ok(
  $$select public.submit_offer(
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
      100,
      'test',
      null,
      now() + interval '1 hour'
    )$$,
  'P0001',
  null,
  'Unapproved Hrayfi cannot submit an Phase 4 offer'
);

select set_config(
  'request.jwt.claim.sub',
  '44444444-4444-4444-4444-444444444444',
  true
);
select lives_ok(
  $$select public.submit_offer(
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
      125,
      'Estimated arrival included',
      null,
      now() + interval '1 hour'
    )$$,
  'Approved eligible Hrayfi can submit an estimated-arrival offer'
);

select is(
  (select estimated_arrival_at
   from public.offers
   where request_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'
     and hrayfi_profile_id = '44444444-4444-4444-4444-444444444444'
   limit 1) is not null,
  true,
  'Estimated arrival is persisted on the offer'
);

select * from finish();
rollback;
