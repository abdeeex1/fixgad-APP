begin;
\ir ../test-support/fixtures.sql

insert into public.hrayfi_verification_documents(
  profile_id, kind, storage_path, mime_type
)
values (
  '44444444-4444-4444-4444-444444444444',
  'certificate',
  '44444444-4444-4444-4444-444444444444/certificate/test.jpg',
  'image/jpeg'
);

update public.wallet_topup_settings
set enabled = true,
    beneficiary_name = 'Test Beneficiary',
    bank_name = 'Test Bank',
    iban = 'TEST-IBAN',
    finance_email = 'finance@example.test'
where id = 1;

insert into public.wallet_topup_requests(
  id, hrayfi_profile_id, amount, reference, status
)
values (
  'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10',
  '44444444-4444-4444-4444-444444444444',
  100,
  'FIXGAD-TEST01',
  'awaiting_payment'
);

select plan(22);
set local role authenticated;

select set_config(
  'request.jwt.claim.sub',
  '11111111-1111-1111-1111-111111111111',
  true
);
select is(public.is_admin(), false, 'A customer is not an Owner');
select throws_ok(
  $$select public.grant_admin_department_role(
      '11111111-1111-1111-1111-111111111111',
      'owner'
    )$$,
  'P0001',
  null,
  'A customer cannot assign an administrator role'
);
select is(
  (select count(*)::integer
   from public.hrayfi_verification_documents
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  0,
  'A customer cannot read another Hrayfi identity document'
);
select is(
  (select count(*)::integer
   from public.wallet_topup_requests
   where id = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10'),
  0,
  'A customer cannot read another Hrayfi top-up request'
);
select throws_ok(
  $$select public.wallet_topup_settings_for_hrayfi(null)$$,
  'P0001',
  null,
  'A customer cannot request Hrayfi bank settings'
);

select set_config(
  'request.jwt.claim.sub',
  '55555555-5555-5555-5555-555555555555',
  true
);
select is(public.is_admin(), true, 'An existing admin is preserved as Owner');
select lives_ok(
  $$select public.grant_admin_department_role(
      '33333333-3333-3333-3333-333333333333',
      'hrayfi_verification_officer'
    )$$,
  'An Owner can assign the verification role'
);
select lives_ok(
  $$select public.grant_admin_department_role(
      '22222222-2222-2222-2222-222222222222',
      'finance_manager'
    )$$,
  'An Owner can assign the finance role'
);

select set_config(
  'request.jwt.claim.sub',
  '33333333-3333-3333-3333-333333333333',
  true
);
select is(public.is_admin(), false, 'A verification officer is not a global Owner');
select is(
  public.is_verification_officer(),
  true,
  'A verification officer has verification authorization'
);
select is(
  public.is_finance_manager(),
  false,
  'A verification officer does not have finance authorization'
);
select is(
  (select count(*)::integer
   from public.hrayfi_verification_documents
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  1,
  'A verification officer can review identity evidence'
);
select is(
  (select count(*)::integer
   from public.wallet_topup_requests
   where id = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10'),
  0,
  'A verification officer cannot read finance requests'
);

select set_config(
  'request.jwt.claim.sub',
  '22222222-2222-2222-2222-222222222222',
  true
);
select is(public.is_admin(), false, 'A finance manager is not a global Owner');
select is(
  public.is_finance_manager(),
  true,
  'A finance manager has finance authorization'
);
select is(
  public.is_verification_officer(),
  false,
  'A finance manager does not have verification authorization'
);
select is(
  (select count(*)::integer
   from public.wallet_topup_requests
   where id = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10'),
  1,
  'A finance manager can review top-up requests'
);
select is(
  (select count(*)::integer
   from public.hrayfi_verification_documents
   where profile_id = '44444444-4444-4444-4444-444444444444'),
  0,
  'A finance manager cannot read identity evidence'
);

select set_config(
  'request.jwt.claim.sub',
  '44444444-4444-4444-4444-444444444444',
  true
);
select ok(
  (public.wallet_topup_settings_for_hrayfi(null)->>'iban') is null,
  'Bank details are omitted before a Hrayfi has a pending top-up'
);
select ok(
  (public.wallet_topup_settings_for_hrayfi(null)->>'finance_email') is null,
  'Finance email is never exposed to a Hrayfi'
);
select is(
  public.wallet_topup_settings_for_hrayfi(
    'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10'
  )->>'iban',
  'TEST-IBAN',
  'Bank details are available for the Hrayfi own pending request'
);
select ok(
  (public.wallet_topup_settings_for_hrayfi(
    'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee10'
  )->>'finance_email') is null,
  'Pending top-up access still excludes finance email'
);

select * from finish();
rollback;
