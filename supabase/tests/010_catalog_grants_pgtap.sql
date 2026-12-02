begin;
\ir ../test-support/fixtures.sql
select plan(19);

set local role authenticated;

select ok(
  not exists (
    select 1
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname in (
        'profiles','user_roles','customer_profiles','hrayfi_applications',
        'hrayfi_profiles','service_requests','service_request_photos','offers',
        'bookings','conversations','conversation_participants','messages',
        'reviews','notifications','wallet_accounts','wallet_transactions',
        'commissions','reports','admin_audit_logs'
      )
      and not c.relrowsecurity
  ),
  'Every protected public table has RLS enabled'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'service_requests'
      and policyname = 'requests_customer_select'
  ),
  'Customer/Hrayfi request select policy exists'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'messages'
      and policyname = 'messages_insert'
  ),
  'Message participant insert policy exists'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'customer_request_photos_insert'
  ),
  'Private photo insert policy exists'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'customer_request_photos_select'
  ),
  'Private photo select policy exists'
);

select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'customer_request_photos_delete'
  ),
  'Private photo delete policy exists'
);

select set_config('request.jwt.claim.sub',
                  '11111111-1111-1111-1111-111111111111',
                  true);

insert into storage.objects(bucket_id, name)
values (
  'customer-request-photos',
  'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/owner-upload.jpg'
);

select ok(
  exists (
    select 1
    from storage.objects
    where bucket_id = 'customer-request-photos'
      and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/owner-upload.jpg'
  ),
  'Owning customer can insert a private photo'
);

select set_config('request.jwt.claim.sub',
                  '22222222-2222-2222-2222-222222222222',
                  true);
select throws_ok(
  $$insert into storage.objects(bucket_id, name)
    values(
      'customer-request-photos',
      'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/foreign-upload.jpg'
    )$$,
  '42501',
  null,
  'Other customer cannot upload to private request path'
);

delete from storage.objects
where bucket_id = 'customer-request-photos'
  and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/owner-upload.jpg';

select ok(
  exists (
    select 1
    from storage.objects
    where bucket_id = 'customer-request-photos'
      and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/owner-upload.jpg'
  ),
  'Other customer cannot delete an owner photo'
);

set local role anon;
select is(
  (select count(*)::integer
   from storage.objects
   where bucket_id = 'customer-request-photos'
     and name = 'private/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1/fixture.jpg'),
  0,
  'Anonymous role cannot select private photo'
);

set local role authenticated;

select ok(
  has_function_privilege(
    'authenticated',
    'public.approve_hrayfi_application(uuid)',
    'EXECUTE'
  ),
  'Authenticated role currently has approval RPC execute'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.reject_hrayfi_application(uuid,text)',
    'EXECUTE'
  ),
  'Authenticated role currently has rejection RPC execute'
);

select ok(
  not has_function_privilege(
    'authenticated',
    'public.audit_admin_action(text,text,uuid,jsonb)',
    'EXECUTE'
  ),
  'Authenticated role cannot execute internal audit function'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.confirm_booking(uuid)',
    'EXECUTE'
  ),
  'Authenticated role can execute booking confirmation'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.start_booking(uuid)',
    'EXECUTE'
  ),
  'Authenticated role can execute booking start'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.complete_booking(uuid)',
    'EXECUTE'
  ),
  'Authenticated role can execute booking completion'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.create_review(uuid,integer,text)',
    'EXECUTE'
  ),
  'Authenticated role can execute review creation'
);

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
    'public.withdraw_offer(uuid)',
    'EXECUTE'
  ),
  'Authenticated role can execute offer withdrawal'
);

select * from finish();
rollback;
