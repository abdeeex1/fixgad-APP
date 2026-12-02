-- New accounts default to Moroccan Arabic while preserving existing preferences.

alter table public.profiles
  alter column locale set default 'ar';

alter table public.customer_profiles
  alter column preferred_language set default 'ar';

update public.categories
set name_ar = case slug
  when 'home-repair' then 'تصليحات الدار'
  when 'electrical' then 'الكهرباء'
  when 'plumbing' then 'السباكة'
  when 'construction' then 'البناء'
  when 'cleaning' then 'النظافة'
  when 'appliances' then 'تصليح الأجهزة'
  when 'painting' then 'الصباغة'
end
where slug in (
  'home-repair', 'electrical', 'plumbing', 'construction',
  'cleaning', 'appliances', 'painting'
);

update public.trades
set name_ar = case slug
  when 'general-handyman' then 'حرفي ديال التصليحات'
  when 'electrician' then 'كهربائي'
  when 'plumber' then 'بلومبي'
  when 'mason' then 'بنّاي'
  when 'painter' then 'صبّاغ'
  when 'cleaner' then 'عامل ديال النظافة'
  when 'appliance-technician' then 'تقني ديال الأجهزة'
  when 'carpenter' then 'نجّار'
end
where slug in (
  'general-handyman', 'electrician', 'plumber', 'mason',
  'painter', 'cleaner', 'appliance-technician', 'carpenter'
);

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_locale text;
begin
  v_locale := lower(coalesce(nullif(trim(new.raw_user_meta_data->>'locale'), ''), 'ar'));
  if v_locale not in ('ar', 'fr', 'en') then
    v_locale := 'ar';
  end if;

  insert into public.profiles(id, locale)
  values (new.id, v_locale)
  on conflict(id) do nothing;

  insert into public.customer_profiles(profile_id, preferred_language)
  values (new.id, v_locale)
  on conflict(profile_id) do nothing;

  insert into public.user_roles(profile_id, role)
  values (new.id, 'customer')
  on conflict(profile_id, role) do nothing;

  insert into public.wallet_accounts(profile_id)
  values (new.id)
  on conflict(profile_id) do nothing;

  if coalesce(new.raw_user_meta_data->>'account_role', 'customer') = 'hrayfi' then
    insert into public.hrayfi_applications(profile_id, status)
    values (new.id, 'pending')
    on conflict do nothing;
  end if;

  return new;
end;
$$;
