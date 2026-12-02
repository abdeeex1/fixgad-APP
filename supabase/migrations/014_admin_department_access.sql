-- Add department-scoped admin access while preserving current admins as Owners.

create table public.admin_department_roles (
  profile_id uuid not null references public.profiles(id) on delete cascade,
  role text not null check (role in (
    'owner',
    'general_manager',
    'customer_support',
    'hrayfi_verification_officer',
    'finance_manager',
    'commercial_manager',
    'commercial_agent',
    'operations_manager',
    'technical_manager',
    'content_manager',
    'moderator'
  )),
  assigned_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  primary key (profile_id, role)
);

alter table public.admin_department_roles enable row level security;
revoke all on public.admin_department_roles from public, anon, authenticated;

insert into public.admin_department_roles(profile_id, role)
select profile_id, 'owner'
from public.user_roles
where role = 'admin'
on conflict (profile_id, role) do nothing;

create or replace function public.has_admin_department_role(p_role text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select auth.uid() is not null and exists (
    select 1
    from public.admin_department_roles role_assignment
    where role_assignment.profile_id = auth.uid()
      and role_assignment.role = p_role
  );
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.has_admin_department_role('owner');
$$;

create or replace function public.is_verification_officer()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_admin()
    or public.has_admin_department_role('hrayfi_verification_officer');
$$;

create or replace function public.is_finance_manager()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_admin()
    or public.has_admin_department_role('finance_manager');
$$;

revoke all on function public.has_admin_department_role(text)
  from public, anon;
revoke all on function public.is_admin()
  from public, anon;
revoke all on function public.is_verification_officer()
  from public, anon;
revoke all on function public.is_finance_manager()
  from public, anon;
grant execute on function public.has_admin_department_role(text)
  to authenticated;
grant execute on function public.is_admin()
  to authenticated;
grant execute on function public.is_verification_officer()
  to authenticated;
grant execute on function public.is_finance_manager()
  to authenticated;

create or replace function public.grant_admin_department_role(
  p_profile_id uuid,
  p_role text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'Only an Owner may assign administrator roles';
  end if;
  if p_profile_id is null
     or p_role is null
     or p_role not in (
       'owner',
       'general_manager',
       'customer_support',
       'hrayfi_verification_officer',
       'finance_manager',
       'commercial_manager',
       'commercial_agent',
       'operations_manager',
       'technical_manager',
       'content_manager',
       'moderator'
     ) then
    raise exception 'Invalid administrator role assignment';
  end if;

  insert into public.admin_department_roles(profile_id, role, assigned_by)
  values (p_profile_id, p_role, auth.uid())
  on conflict (profile_id, role) do nothing;

  insert into public.user_roles(profile_id, role, granted_by)
  values (p_profile_id, 'admin', auth.uid())
  on conflict (profile_id, role) do nothing;

  perform public.audit_admin_action(
    'grant_admin_department_role',
    'admin_department_roles',
    p_profile_id,
    jsonb_build_object('role', p_role)
  );
end;
$$;

create or replace function public.revoke_admin_department_role(
  p_profile_id uuid,
  p_role text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'Only an Owner may revoke administrator roles';
  end if;
  if p_profile_id is null or p_role is null then
    raise exception 'Administrator profile and role are required';
  end if;
  if p_role = 'owner' and not exists (
    select 1
    from public.admin_department_roles role_assignment
    where role_assignment.role = 'owner'
      and role_assignment.profile_id <> p_profile_id
  ) then
    raise exception 'The last Owner cannot be removed';
  end if;

  delete from public.admin_department_roles
  where profile_id = p_profile_id
    and role = p_role;
  if not found then
    raise exception 'Administrator role assignment not found';
  end if;

  if not exists (
    select 1 from public.admin_department_roles
    where profile_id = p_profile_id
  ) then
    delete from public.user_roles
    where profile_id = p_profile_id and role = 'admin';
  end if;

  perform public.audit_admin_action(
    'revoke_admin_department_role',
    'admin_department_roles',
    p_profile_id,
    jsonb_build_object('role', p_role)
  );
end;
$$;

revoke all on function public.grant_admin_department_role(uuid, text)
  from public, anon;
revoke all on function public.revoke_admin_department_role(uuid, text)
  from public, anon;
grant execute on function public.grant_admin_department_role(uuid, text)
  to authenticated;
grant execute on function public.revoke_admin_department_role(uuid, text)
  to authenticated;

drop policy if exists hrayfi_applications_select
  on public.hrayfi_applications;
create policy hrayfi_applications_select
on public.hrayfi_applications for select to authenticated
using (
  profile_id = auth.uid()
  or public.is_verification_officer()
);

drop policy if exists hrayfi_verification_documents_select
  on public.hrayfi_verification_documents;
create policy hrayfi_verification_documents_select
on public.hrayfi_verification_documents for select to authenticated
using (
  profile_id = auth.uid()
  or public.is_verification_officer()
);

drop policy if exists hrayfi_verification_storage_select
  on storage.objects;
create policy hrayfi_verification_storage_select
on storage.objects for select to authenticated
using (
  bucket_id = 'hrayfi-verification-documents'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.is_verification_officer()
  )
);

create or replace function public.approve_hrayfi_application(
  p_application_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_application public.hrayfi_applications%rowtype;
begin
  if not public.is_verification_officer() then
    raise exception 'Only an authorized verification officer may approve Hrayfi applications';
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

create or replace function public.reject_hrayfi_application(
  p_application_id uuid,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_profile_id uuid;
begin
  if not public.is_verification_officer() then
    raise exception 'Only an authorized verification officer may reject Hrayfi applications';
  end if;

  select profile_id into v_profile_id
  from public.hrayfi_applications
  where id = p_application_id
  for update;

  if v_profile_id is null then
    raise exception 'Hrayfi application not found';
  end if;

  update public.hrayfi_applications
  set status = 'rejected',
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      rejection_reason = nullif(p_reason, ''),
      updated_at = now()
  where id = p_application_id;

  update public.hrayfi_profiles
  set approved_at = null,
      approved_by = null,
      is_available = false,
      updated_at = now()
  where profile_id = v_profile_id;

  delete from public.user_roles
  where profile_id = v_profile_id and role = 'hrayfi';

  update public.offers
  set status = 'withdrawn', updated_at = now()
  where hrayfi_profile_id = v_profile_id
    and status = 'submitted';

  perform public.audit_admin_action(
    'reject_hrayfi',
    'hrayfi_applications',
    p_application_id,
    jsonb_build_object('profile_id', v_profile_id, 'reason', p_reason)
  );
end;
$$;

grant execute on function public.approve_hrayfi_application(uuid)
  to authenticated;
grant execute on function public.reject_hrayfi_application(uuid, text)
  to authenticated;

drop policy if exists wallet_topup_settings_public_read
  on public.wallet_topup_settings;
drop policy if exists wallet_topup_settings_locked_select
  on public.wallet_topup_settings;
create policy wallet_topup_settings_finance_select
on public.wallet_topup_settings for select to authenticated
using (public.is_finance_manager());

drop policy if exists wallet_topup_requests_select
  on public.wallet_topup_requests;
create policy wallet_topup_requests_select
on public.wallet_topup_requests for select to authenticated
using (
  hrayfi_profile_id = auth.uid()
  or public.is_finance_manager()
);

drop policy if exists wallet_topup_receipt_owner_read
  on storage.objects;
create policy wallet_topup_receipt_owner_read
on storage.objects for select to authenticated
using (
  bucket_id = 'wallet-topup-receipts'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or (
      public.is_finance_manager()
      and exists (
        select 1
        from public.wallet_topup_requests request
        where request.receipt_storage_path = name
      )
    )
  )
);

create or replace function public.wallet_topup_settings_for_hrayfi(
  p_request_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_settings public.wallet_topup_settings%rowtype;
  v_request public.wallet_topup_requests%rowtype;
  v_result jsonb;
begin
  if not public.is_approved_hrayfi() then
    raise exception 'Top-up settings are available only to approved Hrayfis';
  end if;

  select * into v_settings
  from public.wallet_topup_settings
  where id = 1;
  if v_settings.id is null then
    raise exception 'Top-up settings are unavailable';
  end if;

  v_result := jsonb_build_object(
    'enabled', v_settings.enabled,
    'conversion_rate_dh', v_settings.conversion_rate_dh,
    'min_amount', v_settings.min_amount,
    'max_amount', v_settings.max_amount,
    'preset_amounts', v_settings.preset_amounts
  );

  if p_request_id is not null then
    select * into v_request
    from public.wallet_topup_requests
    where id = p_request_id
      and hrayfi_profile_id = auth.uid()
      and status in (
        'awaiting_payment',
        'payment_proof_submitted',
        'under_verification',
        'more_information_required'
      );
    if v_request.id is null then
      raise exception 'Pending top-up request not found';
    end if;

    v_result := v_result || jsonb_build_object(
      'beneficiary_name', v_settings.beneficiary_name,
      'bank_name', v_settings.bank_name,
      'branch', v_settings.branch,
      'rib', v_settings.rib,
      'iban', v_settings.iban,
      'swift', v_settings.swift,
      'instructions', v_settings.instructions
    );
  end if;

  return v_result;
end;
$$;

revoke all on function public.wallet_topup_settings_for_hrayfi(uuid)
  from public, anon;
grant execute on function public.wallet_topup_settings_for_hrayfi(uuid)
  to authenticated;

create or replace function public.approve_wallet_topup(p_request_id uuid)
returns numeric
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_request public.wallet_topup_requests%rowtype;
  v_wallet public.wallet_accounts%rowtype;
  v_settings public.wallet_topup_settings%rowtype;
  v_credits numeric(14,2);
begin
  if not public.is_finance_manager() then
    raise exception 'Only authorized Finance staff or an Owner may approve top-ups';
  end if;

  select * into v_request
  from public.wallet_topup_requests
  where id = p_request_id
  for update;

  if v_request.id is null then
    raise exception 'طلب تعبئة الرصيد ما كاينش';
  end if;
  if v_request.status = 'credits_added' then
    return v_request.amount;
  end if;
  if v_request.status not in (
    'payment_proof_submitted',
    'under_verification'
  ) then
    raise exception 'خاص إثبات التحويل يتراجع قبل الموافقة';
  end if;

  select * into v_settings
  from public.wallet_topup_settings
  where id = 1;

  v_credits := round(v_request.amount / v_settings.conversion_rate_dh, 2);

  select * into v_wallet
  from public.wallet_accounts
  where profile_id = v_request.hrayfi_profile_id
  for update;

  insert into public.wallet_transactions(
    wallet_account_id, type, amount, balance_after,
    reference, metadata, created_by
  )
  values (
    v_request.hrayfi_profile_id,
    'adjustment',
    v_credits,
    v_wallet.balance + v_credits,
    v_request.reference,
    jsonb_build_object(
      'payment_request_id', v_request.id,
      'bank_amount_dh', v_request.amount
    ),
    auth.uid()
  )
  on conflict do nothing;

  update public.wallet_accounts
  set balance = v_wallet.balance + v_credits,
      updated_at = now()
  where profile_id = v_request.hrayfi_profile_id;

  update public.wallet_topup_requests
  set status = 'credits_added',
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      updated_at = now()
  where id = p_request_id;

  insert into public.notifications(
    profile_id, title, body, type, payload
  )
  values (
    v_request.hrayfi_profile_id,
    'زادو لك الرصيد',
    'تضافو ' || v_credits::text || ' كريديت للحساب ديالك.',
    'wallet.topup.approved',
    jsonb_build_object('request_id', p_request_id, 'credits', v_credits)
  );

  perform public.audit_admin_action(
    'approve_wallet_topup',
    'wallet_topup_requests',
    p_request_id,
    jsonb_build_object('credits', v_credits)
  );

  return v_credits;
end;
$$;

revoke all on function public.approve_wallet_topup(uuid)
  from public, anon;
grant execute on function public.approve_wallet_topup(uuid)
  to authenticated;
