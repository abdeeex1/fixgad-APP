-- Private Hrayfi identity uploads and document-gated application submission.

alter table public.hrayfi_applications
  add column legal_name text,
  add column contact_phone text,
  add column city text,
  add column profession text,
  add column years_experience integer check (
    years_experience is null or years_experience between 0 and 60
  ),
  add column category_id uuid references public.categories(id),
  add column trade_id uuid references public.trades(id);

create table public.hrayfi_verification_documents (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (
    kind in (
      'cin_front',
      'cin_back',
      'diploma',
      'certificate',
      'work_certificate',
      'portfolio',
      'other'
    )
  ),
  storage_path text not null unique,
  mime_type text not null check (
    mime_type in ('image/jpeg', 'image/png', 'image/webp', 'application/pdf')
  ),
  created_at timestamptz not null default now()
);

create index hrayfi_verification_documents_profile_kind_idx
  on public.hrayfi_verification_documents(profile_id, kind, created_at desc);

alter table public.hrayfi_verification_documents enable row level security;

create policy hrayfi_verification_documents_select
on public.hrayfi_verification_documents for select to authenticated
using (profile_id = auth.uid() or public.is_admin());

create policy hrayfi_verification_documents_insert
on public.hrayfi_verification_documents for insert to authenticated
with check (
  profile_id = auth.uid()
  and exists (
    select 1
    from public.hrayfi_applications application
    where application.profile_id = auth.uid()
      and application.status in ('draft', 'pending')
      and application.reviewed_at is null
  )
);

create policy hrayfi_verification_documents_delete
on public.hrayfi_verification_documents for delete to authenticated
using (
  profile_id = auth.uid()
  and exists (
    select 1
    from public.hrayfi_applications application
    where application.profile_id = auth.uid()
      and application.status = 'draft'
      and application.reviewed_at is null
  )
);

grant select, insert, delete on public.hrayfi_verification_documents to authenticated;

drop policy if exists hrayfi_applications_insert on public.hrayfi_applications;
create policy hrayfi_applications_insert
on public.hrayfi_applications for insert to authenticated
with check (profile_id = auth.uid() and status = 'draft');

create or replace function public.save_hrayfi_application_draft(
  p_legal_name text,
  p_contact_phone text,
  p_city text,
  p_profession text,
  p_years_experience integer,
  p_category_id uuid,
  p_trade_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_application_id uuid;
  v_legacy_pending_id uuid;
begin
  if auth.uid() is null or not public.has_role('customer') then
    raise exception 'Sign in as a customer before applying';
  end if;

  if length(trim(coalesce(p_legal_name, ''))) < 2
     or length(trim(coalesce(p_contact_phone, ''))) < 8
     or length(trim(coalesce(p_city, ''))) < 2
     or length(trim(coalesce(p_profession, ''))) < 2
     or p_years_experience is null
     or p_years_experience not between 0 and 60 then
    raise exception 'Complete your legal name, phone, city, profession, and experience';
  end if;

  if not exists (
    select 1
    from public.category_trades ct
    join public.categories c on c.id = ct.category_id and c.is_active
    join public.trades t on t.id = ct.trade_id and t.is_active
    where ct.category_id = p_category_id and ct.trade_id = p_trade_id
  ) then
    raise exception 'Choose an active service category and trade';
  end if;

  select id into v_application_id
  from public.hrayfi_applications
  where profile_id = auth.uid() and status = 'draft'
  for update;

  if v_application_id is null then
    select id into v_legacy_pending_id
    from public.hrayfi_applications
    where profile_id = auth.uid()
      and status = 'pending'
      and reviewed_at is null
      and legal_name is null
    for update;

    if v_legacy_pending_id is not null then
      update public.hrayfi_applications
      set status = 'draft', updated_at = now()
      where id = v_legacy_pending_id;
      v_application_id := v_legacy_pending_id;
    end if;
  end if;

  if v_application_id is null then
    if exists (
      select 1 from public.hrayfi_applications
      where profile_id = auth.uid()
    ) then
      raise exception 'Your Hrayfi application has already been submitted or reviewed';
    end if;

    insert into public.hrayfi_applications(profile_id, status)
    values (auth.uid(), 'draft')
    returning id into v_application_id;
  end if;

  update public.hrayfi_applications
  set legal_name = trim(p_legal_name),
      contact_phone = trim(p_contact_phone),
      city = trim(p_city),
      profession = trim(p_profession),
      years_experience = p_years_experience,
      category_id = p_category_id,
      trade_id = p_trade_id,
      updated_at = now()
  where id = v_application_id;

  return v_application_id;
end;
$$;

insert into storage.buckets(
  id, name, public, file_size_limit, allowed_mime_types
)
values (
  'hrayfi-verification-documents',
  'hrayfi-verification-documents',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
on conflict(id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy hrayfi_verification_storage_insert
on storage.objects for insert to authenticated
with check (
  bucket_id = 'hrayfi-verification-documents'
  and (storage.foldername(name))[1] = auth.uid()::text
  and (storage.foldername(name))[2] in (
    'cin_front', 'cin_back', 'diploma', 'certificate',
    'work_certificate', 'portfolio', 'other'
  )
  and exists (
    select 1
    from public.hrayfi_applications application
    where application.profile_id = auth.uid()
      and application.status in ('draft', 'pending')
      and application.reviewed_at is null
  )
);

create policy hrayfi_verification_storage_select
on storage.objects for select to authenticated
using (
  bucket_id = 'hrayfi-verification-documents'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.is_admin()
  )
);

create policy hrayfi_verification_storage_delete
on storage.objects for delete to authenticated
using (
  bucket_id = 'hrayfi-verification-documents'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (
    select 1
    from public.hrayfi_applications application
    where application.profile_id = auth.uid()
      and application.status = 'draft'
      and application.reviewed_at is null
  )
);

create or replace function public.submit_hrayfi_application(p_motivation text default null)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_application_id uuid;
begin
  if auth.uid() is null or not public.has_role('customer') then
    raise exception 'Sign in as a customer before submitting an application';
  end if;

  select id into v_application_id
  from public.hrayfi_applications
  where profile_id = auth.uid()
    and status = 'draft'
  for update;

  if v_application_id is null then
    raise exception 'No editable Hrayfi application was found';
  end if;

  if not exists (
    select 1
    from public.hrayfi_applications application
    join public.category_trades ct
      on ct.category_id = application.category_id
     and ct.trade_id = application.trade_id
    join public.categories category
      on category.id = ct.category_id and category.is_active
    join public.trades trade
      on trade.id = ct.trade_id and trade.is_active
    where application.id = v_application_id
      and length(trim(coalesce(application.legal_name, ''))) >= 2
      and length(trim(coalesce(application.contact_phone, ''))) >= 8
      and length(trim(coalesce(application.city, ''))) >= 2
      and length(trim(coalesce(application.profession, ''))) >= 2
      and application.years_experience between 0 and 60
  ) then
    raise exception 'Complete and validate your application details before submitting';
  end if;

  if not exists (
    select 1
    from public.hrayfi_verification_documents
    where profile_id = auth.uid() and kind = 'cin_front'
  ) or not exists (
    select 1
    from public.hrayfi_verification_documents
    where profile_id = auth.uid() and kind = 'cin_back'
  ) then
    raise exception 'Capture and upload both sides of your CIN before submitting';
  end if;

  update public.hrayfi_applications
  set status = 'pending',
      motivation = nullif(trim(p_motivation), ''),
      identity_document_url = null,
      updated_at = now()
  where id = v_application_id;

  return v_application_id;
end;
$$;

create or replace function public.approve_hrayfi_application(p_application_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_application public.hrayfi_applications%rowtype;
begin
  if not public.is_admin() then
    raise exception 'Only administrators may approve Hrayfi applications';
  end if;

  select * into v_application
  from public.hrayfi_applications
  where id = p_application_id and status = 'pending'
  for update;

  if v_application.id is null then
    raise exception 'Pending Hrayfi application not found';
  end if;

  if not exists (
    select 1
    from public.hrayfi_verification_documents
    where profile_id = v_application.profile_id and kind = 'cin_front'
  ) or not exists (
    select 1
    from public.hrayfi_verification_documents
    where profile_id = v_application.profile_id and kind = 'cin_back'
  ) then
    raise exception 'Both sides of the national ID must be available before approval';
  end if;

  update public.hrayfi_applications
  set status = 'approved',
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      updated_at = now()
  where id = p_application_id;

  insert into public.hrayfi_profiles(profile_id, approved_at, approved_by)
  values (v_application.profile_id, now(), auth.uid())
  on conflict(profile_id) do update
  set approved_at = now(), approved_by = auth.uid(), updated_at = now();

  insert into public.user_roles(profile_id, role, granted_by)
  values (v_application.profile_id, 'hrayfi', auth.uid())
  on conflict(profile_id, role) do update
  set granted_at = now(), granted_by = auth.uid();

  perform public.audit_admin_action(
    'approve_hrayfi',
    'hrayfi_applications',
    p_application_id,
    jsonb_build_object('profile_id', v_application.profile_id)
  );

  insert into public.notifications(profile_id, title, body, type, payload)
  values (
    v_application.profile_id,
    'تقبل الملف ديالك',
    'تقبل الملف ديالك كحرفي. مرحبا بيك فـ FIXGAD.',
    'hrayfi.application.approved',
    jsonb_build_object('application_id', p_application_id)
  );

  return v_application.profile_id;
end;
$$;

revoke all on function public.submit_hrayfi_application(text) from public, anon;
revoke all on function public.save_hrayfi_application_draft(
  text, text, text, text, integer, uuid, uuid
) from public, anon;
revoke all on function public.approve_hrayfi_application(uuid)
  from public, anon;
grant execute on function public.submit_hrayfi_application(text) to authenticated;
grant execute on function public.save_hrayfi_application_draft(
  text, text, text, text, integer, uuid, uuid
) to authenticated;
grant execute on function public.approve_hrayfi_application(uuid)
  to authenticated;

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
    values (new.id, 'draft')
    on conflict do nothing;
  end if;

  return new;
end;
$$;
