-- Customer onboarding and controlled wallet top-ups.

alter table public.customer_profiles
  add column if not exists onboarding_completed boolean not null default false,
  add column if not exists primary_need text;

insert into storage.buckets(
  id, name, public, file_size_limit, allowed_mime_types
)
values (
  'customer-profile-photos',
  'customer-profile-photos',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict(id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy customer_profile_photo_owner_select
on storage.objects for select to authenticated
using (
  bucket_id = 'customer-profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy customer_profile_photo_owner_insert
on storage.objects for insert to authenticated
with check (
  bucket_id = 'customer-profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
);

insert into storage.buckets(
  id, name, public, file_size_limit, allowed_mime_types
)
values (
  'wallet-topup-receipts',
  'wallet-topup-receipts',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict(id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy wallet_topup_receipt_owner_insert
on storage.objects for insert to authenticated
with check (
  bucket_id = 'wallet-topup-receipts'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy wallet_topup_receipt_owner_read
on storage.objects for select to authenticated
using (
  bucket_id = 'wallet-topup-receipts'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.is_admin()
  )
);

create table public.wallet_topup_settings (
  id integer primary key check (id = 1),
  enabled boolean not null default false,
  conversion_rate_dh numeric(12,2) not null default 1
    check (conversion_rate_dh > 0),
  min_amount numeric(12,2) not null default 50
    check (min_amount > 0),
  max_amount numeric(12,2) not null default 5000
    check (max_amount >= min_amount),
  preset_amounts jsonb not null default '[50,100,200,300,500]'::jsonb,
  beneficiary_name text,
  bank_name text,
  branch text,
  rib text,
  iban text,
  swift text,
  finance_email text,
  instructions text,
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now()
);

insert into public.wallet_topup_settings(id)
values (1)
on conflict(id) do nothing;

alter table public.wallet_topup_settings enable row level security;

revoke insert, update, delete on public.wallet_topup_settings
  from anon, authenticated;

create table public.wallet_topup_requests (
  id uuid primary key default gen_random_uuid(),
  hrayfi_profile_id uuid not null references public.hrayfi_profiles(profile_id),
  amount numeric(12,2) not null check (amount > 0),
  reference text not null unique,
  status text not null default 'awaiting_payment'
    check (status in (
      'awaiting_payment',
      'payment_proof_submitted',
      'under_verification',
      'approved',
      'credits_added',
      'rejected',
      'more_information_required',
      'cancelled'
    )),
  bank_reference text,
  receipt_storage_path text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index wallet_topup_request_hrayfi_duplicate_pending
  on public.wallet_topup_requests(hrayfi_profile_id, reference);

alter table public.wallet_topup_requests enable row level security;

create policy wallet_topup_settings_locked_select
on public.wallet_topup_settings for select to authenticated
using (false);

create policy wallet_topup_requests_select
on public.wallet_topup_requests for select to authenticated
using (
  hrayfi_profile_id = auth.uid()
  or public.is_admin()
);

revoke insert, update, delete on public.wallet_topup_requests
  from anon, authenticated;

create index wallet_topup_requests_status_created_idx
  on public.wallet_topup_requests(status, created_at desc);

create or replace function public.create_wallet_topup_request(p_amount numeric)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_settings public.wallet_topup_settings%rowtype;
  v_request public.wallet_topup_requests%rowtype;
  v_reference text;
begin
  if not public.is_approved_hrayfi() then
    raise exception 'غير للحرفيين اللي تقبلو كيتسمحو بطلبة تعبئة الرصيد';
  end if;

  select * into v_settings
  from public.wallet_topup_settings
  where id = 1
  for share;

  if v_settings.id is null or not v_settings.enabled then
    raise exception 'تعبئة الرصيد ما متوفراش دابا';
  end if;
  if p_amount is null
     or p_amount < v_settings.min_amount
     or p_amount > v_settings.max_amount then
    raise exception 'المبلغ خاصو يكون بين الحد الأدنى والحد الأقصى';
  end if;

  loop
    v_reference := 'FIXGAD-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    begin
      insert into public.wallet_topup_requests(
        hrayfi_profile_id, amount, reference
      )
      values (auth.uid(), p_amount, v_reference)
      returning * into v_request;
      exit;
    exception when unique_violation then
      v_request := null;
    end;
  end loop;

  insert into public.notifications(
    profile_id, title, body, type, payload
  )
  values (
    auth.uid(),
    'طلب تعبئة الرصيد تدار',
    'المبلغ: ' || p_amount::text || ' درهم. المرجع: ' || v_reference,
    'wallet.topup.requested',
    jsonb_build_object('request_id', v_request.id, 'reference', v_reference)
  );

  return jsonb_build_object(
    'id', v_request.id,
    'amount', v_request.amount,
    'reference', v_reference,
    'status', v_request.status
  );
end;
$$;

revoke all on function public.create_wallet_topup_request(numeric)
  from public, anon;
grant execute on function public.create_wallet_topup_request(numeric)
  to authenticated;

create or replace function public.submit_wallet_topup_receipt(
  p_request_id uuid,
  p_receipt_storage_path text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_request public.wallet_topup_requests%rowtype;
begin
  if auth.uid() is null or not public.is_approved_hrayfi() then
    raise exception 'غير للحرفيين اللي تقبلو كيتسمحو بارسال وصل التحويل';
  end if;
  if length(trim(coalesce(p_receipt_storage_path, ''))) < 10 then
    raise exception 'خاصك ترفع وصل التحويل';
  end if;

  select * into v_request
  from public.wallet_topup_requests
  where id = p_request_id
    and hrayfi_profile_id = auth.uid()
  for update;

  if v_request.id is null then
    raise exception 'طلب التحويل ما كاينش ولا ماشي ديالك';
  end if;
  if v_request.status not in (
    'awaiting_payment',
    'more_information_required'
  ) then
    raise exception 'وصل التحويل تراجع من قبل أو الطلب ما بقاش قابل للإرسال';
  end if;
  if not (
    p_receipt_storage_path like auth.uid()::text || '/topups/%'
  ) then
    raise exception 'مسار وصل التحويل ما صحيحش';
  end if;

  update public.wallet_topup_requests
  set receipt_storage_path = p_receipt_storage_path,
      status = 'payment_proof_submitted',
      updated_at = now()
  where id = p_request_id;
end;
$$;

revoke all on function public.submit_wallet_topup_receipt(uuid, text)
  from public, anon;
grant execute on function public.submit_wallet_topup_receipt(uuid, text)
  to authenticated;

create or replace function public.approve_wallet_topup(
  p_request_id uuid
)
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
  if not public.is_admin() then
    raise exception 'غير المخولين بإدارة المالية يقدرون يوافقو';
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

update public.commissions c
set status = 'void'
where c.free_job
  and exists (
    select 1
    from public.bookings b
    where b.id = c.booking_id
      and b.status = 'cancelled'
  );
