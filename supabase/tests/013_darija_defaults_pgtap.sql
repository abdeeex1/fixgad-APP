begin;
select plan(4);

insert into auth.users(id, email, aud, role, raw_user_meta_data)
values (
  '66666666-6666-4666-8666-666666666666',
  'darija-default@example.test',
  'authenticated',
  'authenticated',
  '{}'::jsonb
)
on conflict(id) do nothing;

select is(
  (select locale from public.profiles
   where id = '66666666-6666-4666-8666-666666666666'),
  'ar',
  'New profiles default to Moroccan Arabic'
);

select is(
  (select preferred_language from public.customer_profiles
   where profile_id = '66666666-6666-4666-8666-666666666666'),
  'ar',
  'New customer profiles default to Moroccan Arabic'
);

select ok(
  exists (
    select 1 from public.user_roles
    where profile_id = '66666666-6666-4666-8666-666666666666'
      and role = 'customer'
  ),
  'New users receive the customer role'
);

select ok(
  not exists (
    select 1 from public.user_roles
    where profile_id = '66666666-6666-4666-8666-666666666666'
      and role = 'hrayfi'
  ),
  'New users are not granted Hrayfi access'
);

select * from finish();
rollback;
