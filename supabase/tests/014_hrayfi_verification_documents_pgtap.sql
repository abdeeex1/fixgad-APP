begin;
\ir ../test-support/fixtures.sql
insert into auth.users(id, email, aud, role, raw_user_meta_data)
values (
  '66666666-6666-4666-8666-666666666666',
  'new-hrayfi@example.test',
  'authenticated',
  'authenticated',
  '{"account_role":"hrayfi","locale":"ar"}'::jsonb
);
select plan(12);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  '33333333-3333-3333-3333-333333333333',
  true
);

select lives_ok(
  $$insert into public.hrayfi_verification_documents(
      profile_id, kind, storage_path, mime_type
    )
    values (
      '33333333-3333-3333-3333-333333333333',
      'cin_front',
      '33333333-3333-3333-3333-333333333333/cin_front/front.jpg',
      'image/jpeg'
    )$$,
  'The CIN front kind is accepted for the applicant'
);

select lives_ok(
  $$insert into public.hrayfi_verification_documents(
      profile_id, kind, storage_path, mime_type
    )
    values (
      '33333333-3333-3333-3333-333333333333',
      'cin_back',
      '33333333-3333-3333-3333-333333333333/cin_back/back.jpg',
      'image/jpeg'
    )$$,
  'The CIN back kind is accepted for the applicant'
);

select throws_ok(
  $$insert into public.hrayfi_verification_documents(
      profile_id, kind, storage_path, mime_type
    )
    values (
      '44444444-4444-4444-4444-444444444444',
      'cin_front',
      '44444444-4444-4444-4444-444444444444/cin_front/forged.jpg',
      'image/jpeg'
    )$$,
  '42501',
  null,
  'An applicant cannot attach documents to another profile'
);

select throws_ok(
  $$insert into public.hrayfi_verification_documents(
      profile_id, kind, storage_path, mime_type
    )
    values (
      '33333333-3333-3333-3333-333333333333',
      'cin-front',
      '33333333-3333-3333-3333-333333333333/cin-front/invalid.jpg',
      'image/jpeg'
    )$$,
  '23514',
  null,
  'Document kinds outside the accepted contract are rejected'
);

select set_config(
  'request.jwt.claim.sub',
  '66666666-6666-4666-8666-666666666666',
  true
);

select lives_ok(
  $$select public.save_hrayfi_application_draft(
      'Applicant Example',
      '+212600000000',
      'Agadir',
      'Electrician',
      4,
      (select id from public.categories where slug = 'electrical'),
      (select id from public.trades where slug = 'electrician')
    )$$,
  'The applicant can securely save a draft with a valid category and trade'
);

insert into public.hrayfi_verification_documents(
  profile_id, kind, storage_path, mime_type
)
values
  (
    '66666666-6666-4666-8666-666666666666',
    'cin_front',
    '66666666-6666-4666-8666-666666666666/cin_front/front.jpg',
    'image/jpeg'
  ),
  (
    '66666666-6666-4666-8666-666666666666',
    'cin_back',
    '66666666-6666-4666-8666-666666666666/cin_back/back.jpg',
    'image/jpeg'
  );

select lives_ok(
  $$select public.submit_hrayfi_application('Experienced electrician')$$,
  'An application submits after both ID sides are present'
);

select is(
  (select status::text from public.hrayfi_applications
   where profile_id = '66666666-6666-4666-8666-666666666666'),
  'pending',
  'Submitting the application does not grant provider approval'
);

select ok(
  not exists (
    select 1 from public.user_roles
    where profile_id = '66666666-6666-4666-8666-666666666666'
      and role = 'hrayfi'
  ),
  'Only an authorized admin approval can grant the Hrayfi role'
);

select set_config(
  'request.jwt.claim.sub',
  '11111111-1111-1111-1111-111111111111',
  true
);
select throws_ok(
  $$select public.approve_hrayfi_application(
      (select id from public.hrayfi_applications
       where profile_id = '66666666-6666-4666-8666-666666666666')
    )$$,
  'P0001',
  null,
  'A customer cannot approve a Hrayfi application'
);

select set_config(
  'request.jwt.claim.sub',
  '55555555-5555-5555-5555-555555555555',
  true
);
select lives_ok(
  $$select public.approve_hrayfi_application(
      (select id from public.hrayfi_applications
       where profile_id = '66666666-6666-4666-8666-666666666666')
    )$$,
  'An administrator can approve an application with both ID sides'
);

select is(
  (select status::text from public.hrayfi_applications
   where profile_id = '66666666-6666-4666-8666-666666666666'),
  'approved',
  'Admin approval changes the application status'
);

select ok(
  exists (
    select 1 from public.user_roles
    where profile_id = '66666666-6666-4666-8666-666666666666'
      and role = 'hrayfi'
      and granted_by = '55555555-5555-5555-5555-555555555555'
  ),
  'Admin approval is the only path that grants the Hrayfi role'
);

select * from finish();
rollback;
