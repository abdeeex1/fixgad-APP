-- Charge the existing wallet when a customer accepts an offer.

alter type public.wallet_entry_type add value if not exists 'topup';

create table public.commission_settings (
  id integer primary key check (id = 1),
  rate numeric(5,4) not null default 0.1000
    check (rate >= 0 and rate <= 1),
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now()
);

insert into public.commission_settings(id, rate)
values (1, 0.1000)
on conflict(id) do nothing;

alter table public.commission_settings enable row level security;

create policy commission_settings_select
on public.commission_settings for select to authenticated
using (true);

grant select on public.commission_settings to authenticated;
revoke insert, update, delete on public.commission_settings
  from anon, authenticated;

create or replace function public.set_commission_rate(p_rate numeric)
returns numeric
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'Only administrators may change the commission rate';
  end if;
  if p_rate is null or p_rate < 0 or p_rate > 1 then
    raise exception 'Commission rate must be between 0 and 1';
  end if;

  update public.commission_settings
  set rate = p_rate,
      updated_by = auth.uid(),
      updated_at = now()
  where id = 1;

  if not found then
    raise exception 'Commission settings are unavailable';
  end if;

  perform public.audit_admin_action(
    'set_commission_rate',
    'commission_settings',
    null,
    jsonb_build_object('rate', p_rate)
  );

  return p_rate;
end;
$$;

revoke all on function public.set_commission_rate(numeric) from public, anon;
grant execute on function public.set_commission_rate(numeric) to authenticated;

alter table public.commissions
  add column free_job boolean not null default false;

create index commissions_hrayfi_free_job_idx
  on public.commissions(free_job, booking_id)
  where free_job;

create unique index wallet_booking_cancellation_refund_unique
  on public.wallet_transactions(booking_id)
  where type = 'refund'
    and reference = 'booking_cancellation'
    and booking_id is not null;

create or replace function public.accept_service_offer(p_offer_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_request public.service_requests%rowtype;
  v_offer public.offers%rowtype;
  v_hrayfi_profile public.hrayfi_profiles%rowtype;
  v_booking_id uuid;
  v_conversation_id uuid;
  v_balance numeric(14,2);
  v_rate numeric(5,4);
  v_commission_amount numeric(14,2);
  v_free_jobs_used integer;
  v_is_free_job boolean;
begin
  select * into v_offer
  from public.offers
  where id = p_offer_id and status = 'submitted'
  for update;

  if v_offer.id is null then
    raise exception 'Offer not found or not selectable';
  end if;

  select * into v_request
  from public.service_requests
  where id = v_offer.request_id
  for update;

  if v_request.customer_id <> auth.uid() then
    raise exception 'Only the request customer may accept an offer';
  end if;
  if v_request.status not in ('open', 'offered') then
    raise exception 'Request is not accepting offers';
  end if;

  select * into v_hrayfi_profile
  from public.hrayfi_profiles
  where profile_id = v_offer.hrayfi_profile_id
  for update;

  if v_hrayfi_profile.approved_at is null
     or not exists (
       select 1
       from public.user_roles ur
       where ur.profile_id = v_offer.hrayfi_profile_id
         and ur.role = 'hrayfi'
     ) then
    raise exception 'Offer belongs to an unapproved or revoked Hrayfi';
  end if;

  select balance into v_balance
  from public.wallet_accounts
  where profile_id = v_offer.hrayfi_profile_id
  for update;

  if v_balance is null then
    raise exception 'Hrayfi wallet not found';
  end if;

  select rate into v_rate
  from public.commission_settings
  where id = 1
  for share;

  if v_rate is null then
    raise exception 'Commission settings are unavailable';
  end if;

  select count(*) into v_free_jobs_used
  from public.commissions c
  join public.bookings b on b.id = c.booking_id
  where b.hrayfi_profile_id = v_offer.hrayfi_profile_id
    and c.free_job
    and c.status = 'settled';

  v_is_free_job := v_free_jobs_used < 2;
  v_commission_amount := case
    when v_is_free_job then 0
    else round(v_offer.proposed_price * v_rate, 2)
  end;

  if v_balance < v_commission_amount then
    raise exception 'Insufficient credits to accept this booking';
  end if;

  update public.offers
  set status = 'rejected', updated_at = now()
  where request_id = v_request.id
    and status = 'submitted';

  update public.offers
  set status = 'accepted', updated_at = now()
  where id = p_offer_id;

  insert into public.bookings(
    request_id, offer_id, customer_id, hrayfi_profile_id,
    status, scheduled_at
  )
  values (
    v_request.id, p_offer_id, auth.uid(), v_offer.hrayfi_profile_id,
    'pending', v_request.scheduled_at
  )
  returning id into v_booking_id;

  insert into public.commissions(
    booking_id, amount, rate, status, settled_at, free_job
  )
  values (
    v_booking_id, v_commission_amount, v_rate, 'settled', now(), v_is_free_job
  );

  if v_commission_amount > 0 then
    insert into public.wallet_transactions(
      wallet_account_id, type, amount, balance_after, booking_id,
      reference, created_by
    )
    values (
      v_offer.hrayfi_profile_id,
      'commission',
      -v_commission_amount,
      v_balance - v_commission_amount,
      v_booking_id,
      'booking_commission',
      auth.uid()
    );

    update public.wallet_accounts
    set balance = v_balance - v_commission_amount,
        updated_at = now()
    where profile_id = v_offer.hrayfi_profile_id;
  end if;

  update public.service_requests
  set status = 'matched', updated_at = now()
  where id = v_request.id;

  insert into public.conversations(booking_id)
  values (v_booking_id)
  returning id into v_conversation_id;

  insert into public.conversation_participants(conversation_id, profile_id)
  values
    (v_conversation_id, auth.uid()),
    (v_conversation_id, v_offer.hrayfi_profile_id);

  insert into public.notifications(profile_id, title, body, type, payload)
  values (
    v_offer.hrayfi_profile_id,
    'العرض ديالك تقبل',
    case
      when v_is_free_job then 'هاد الخدمة من جوج الخدمات اللولين بلا عمولة.'
      else 'تخصمات ' || v_commission_amount::text || ' كريديت كعمولة على الخدمة.'
    end,
    'offer.accepted',
    jsonb_build_object(
      'booking_id', v_booking_id,
      'commission', v_commission_amount,
      'free_job', v_is_free_job
    )
  );

  return v_booking_id;
end;
$$;

create or replace function public.cancel_booking(
  p_booking_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_booking public.bookings%rowtype;
  v_commission public.commissions%rowtype;
  v_balance numeric(14,2);
begin
  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if v_booking.id is null then
    raise exception 'Booking not found';
  end if;
  if v_booking.customer_id <> auth.uid()
     and v_booking.hrayfi_profile_id <> auth.uid()
     and not public.is_admin() then
    raise exception 'Not authorized to cancel this booking';
  end if;
  if v_booking.status not in ('pending', 'confirmed', 'in_progress') then
    raise exception 'Booking cannot be cancelled in its current state';
  end if;

  update public.bookings
  set status = 'cancelled',
      cancelled_at = now(),
      cancellation_reason = nullif(p_reason, ''),
      updated_at = now()
  where id = p_booking_id;

  update public.service_requests
  set status = 'cancelled', updated_at = now()
  where id = v_booking.request_id;

  update public.offers
  set status = 'withdrawn', updated_at = now()
  where id = v_booking.offer_id
    and status = 'accepted';

  select * into v_commission
  from public.commissions
  where booking_id = p_booking_id and status = 'settled'
  for update;

  if v_commission.id is not null then
    if v_commission.amount > 0 then
      select balance into v_balance
      from public.wallet_accounts
      where profile_id = v_booking.hrayfi_profile_id
      for update;

      if v_balance is null then
        raise exception 'Hrayfi wallet not found for commission refund';
      end if;

      insert into public.wallet_transactions(
        wallet_account_id, type, amount, balance_after, booking_id,
        reference, created_by
      )
      values (
        v_booking.hrayfi_profile_id,
        'refund',
        v_commission.amount,
        v_balance + v_commission.amount,
        p_booking_id,
        'booking_cancellation',
        auth.uid()
      );

      update public.wallet_accounts
      set balance = v_balance + v_commission.amount,
          updated_at = now()
      where profile_id = v_booking.hrayfi_profile_id;
    end if;

    update public.commissions
    set status = case when free_job then 'void' else 'refunded' end
    where id = v_commission.id;
  end if;

  insert into public.notifications(profile_id, title, body, type, payload)
  select participant_id,
         'تلغات الخدمة',
         'تلغات الخدمة المرتبطة بهاد الحجز.',
         'booking.cancelled',
         jsonb_build_object('booking_id', p_booking_id)
  from (
    select v_booking.customer_id as participant_id
    union
    select v_booking.hrayfi_profile_id
  ) participants
  where participant_id <> auth.uid();
end;
$$;

revoke all on function public.accept_service_offer(uuid) from public, anon;
grant execute on function public.accept_service_offer(uuid) to authenticated;

revoke all on function public.cancel_booking(uuid, text) from public, anon;
grant execute on function public.cancel_booking(uuid, text) to authenticated;
