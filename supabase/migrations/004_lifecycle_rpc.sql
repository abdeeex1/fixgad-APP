-- FIXGAD Phase 2 - 004: trusted lifecycle RPCs
-- Review only. Do not apply automatically.

create or replace function public.audit_admin_action(
  p_action text,
  p_target_table text default null,
  p_target_id uuid default null,
  p_metadata jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.admin_audit_logs(actor_id, action, target_table, target_id, metadata)
  values (auth.uid(), p_action, p_target_table, p_target_id, p_metadata);
end;
$$;

create or replace function public.approve_hrayfi_application(p_application_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_profile_id uuid;
begin
  if not public.is_admin() then
    raise exception 'Only administrators may approve Hrayfi applications';
  end if;

  select profile_id into v_profile_id
  from public.hrayfi_applications
  where id = p_application_id
  for update;

  if v_profile_id is null then
    raise exception 'Hrayfi application not found';
  end if;

  update public.hrayfi_applications
  set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(), updated_at = now()
  where id = p_application_id;

  insert into public.hrayfi_profiles(profile_id, approved_at, approved_by)
  values (v_profile_id, now(), auth.uid())
  on conflict(profile_id) do update
  set approved_at = now(), approved_by = auth.uid(), updated_at = now();

  insert into public.user_roles(profile_id, role, granted_by)
  values (v_profile_id, 'hrayfi', auth.uid())
  on conflict(profile_id, role) do update
  set granted_at = now(), granted_by = auth.uid();

  perform public.audit_admin_action(
    'approve_hrayfi',
    'hrayfi_applications',
    p_application_id,
    jsonb_build_object('profile_id', v_profile_id)
  );

  return v_profile_id;
end;
$$;

create or replace function public.reject_hrayfi_application(p_application_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_profile_id uuid;
begin
  if not public.is_admin() then
    raise exception 'Only administrators may reject Hrayfi applications';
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
  set approved_at = null, approved_by = null, is_available = false, updated_at = now()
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

create or replace function public.create_service_request(
  p_category_id uuid,
  p_trade_id uuid,
  p_title text,
  p_description text,
  p_lat double precision,
  p_lng double precision,
  p_address_text text default null,
  p_radius_meters integer default 5000,
  p_scheduled_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_id uuid;
begin
  if not public.has_role('customer') then
    raise exception 'Only customers may create service requests';
  end if;
  if p_radius_meters not in (2000, 5000, 10000) then
    raise exception 'Radius must be 2000, 5000, or 10000 meters';
  end if;
  if length(trim(p_title)) = 0 or length(trim(p_description)) = 0 then
    raise exception 'Title and description are required';
  end if;
  if not exists (
    select 1
    from public.category_trades ct
    where ct.category_id = p_category_id and ct.trade_id = p_trade_id
  ) then
    raise exception 'Trade is not valid for category';
  end if;

  insert into public.service_requests(
    customer_id, category_id, trade_id, title, description, status,
    location, address_text, preferred_radius_meters, scheduled_at
  )
  values (
    auth.uid(), p_category_id, p_trade_id, trim(p_title), trim(p_description), 'open',
    st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography,
    nullif(p_address_text, ''), p_radius_meters, p_scheduled_at
  )
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.publish_service_request(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.service_requests
  set status = 'open', updated_at = now()
  where id = p_request_id
    and customer_id = auth.uid()
    and status = 'draft';

  if not found then
    raise exception 'Only the customer may publish a draft request';
  end if;
end;
$$;

create or replace function public.cancel_service_request(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.service_requests
  set status = 'cancelled', updated_at = now()
  where id = p_request_id
    and customer_id = auth.uid()
    and status in ('draft', 'open', 'offered');

  if not found then
    raise exception 'Request cannot be cancelled';
  end if;

  update public.offers
  set status = 'withdrawn', updated_at = now()
  where request_id = p_request_id
    and status = 'submitted';
end;
$$;

create or replace function public.submit_offer(
  p_request_id uuid,
  p_proposed_price numeric,
  p_message text default null,
  p_valid_until timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_offer_id uuid;
begin
  if not public.is_approved_hrayfi() then
    raise exception 'Only approved Hrayfis may submit offers';
  end if;
  if p_proposed_price < 0 then
    raise exception 'Offer price cannot be negative';
  end if;
  if not public.request_eligible_for_current_hrayfi(p_request_id) then
    raise exception 'Request is not eligible for this Hrayfi';
  end if;

  insert into public.offers(
    request_id, hrayfi_profile_id, proposed_price, message, valid_until
  )
  values (p_request_id, auth.uid(), p_proposed_price, nullif(p_message, ''), p_valid_until)
  on conflict(request_id, hrayfi_profile_id) do update
  set proposed_price = excluded.proposed_price,
      message = excluded.message,
      valid_until = excluded.valid_until,
      status = 'submitted',
      updated_at = now()
  where public.offers.status = 'withdrawn'
  returning id into v_offer_id;

  if v_offer_id is null then
    raise exception 'Offer already exists or cannot be submitted';
  end if;

  update public.service_requests
  set status = 'offered', updated_at = now()
  where id = p_request_id and status = 'open';

  return v_offer_id;
end;
$$;

create or replace function public.withdraw_offer(p_offer_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.offers
  set status = 'withdrawn', updated_at = now()
  where id = p_offer_id
    and hrayfi_profile_id = auth.uid()
    and status = 'submitted';

  if not found then
    raise exception 'Offer cannot be withdrawn';
  end if;
end;
$$;

create or replace function public.accept_service_offer(p_offer_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_request record;
  v_offer record;
  v_hrayfi_profile record;
  v_booking_id uuid;
  v_conversation_id uuid;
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
    'Offer accepted',
    'Your offer was accepted.',
    'offer.accepted',
    jsonb_build_object('booking_id', v_booking_id)
  );

  return v_booking_id;
end;
$$;

create or replace function public.confirm_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.bookings
  set status = 'confirmed', confirmed_at = now(), updated_at = now()
  where id = p_booking_id
    and hrayfi_profile_id = auth.uid()
    and status = 'pending';

  if not found then
    raise exception 'Only the assigned Hrayfi may confirm the booking';
  end if;
end;
$$;

create or replace function public.start_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.bookings
  set status = 'in_progress', started_at = now(), updated_at = now()
  where id = p_booking_id
    and hrayfi_profile_id = auth.uid()
    and status = 'confirmed';

  if not found then
    raise exception 'Only the assigned Hrayfi may start a confirmed booking';
  end if;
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

  insert into public.notifications(profile_id, title, body, type, payload)
  select participant_id,
         'Booking cancelled',
         'The booking was cancelled.',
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

create or replace function public.complete_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_booking public.bookings%rowtype;
begin
  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if v_booking.id is null then
    raise exception 'Booking not found';
  end if;
  if v_booking.status <> 'in_progress' then
    raise exception 'Booking is not in progress';
  end if;

  if v_booking.customer_id = auth.uid() then
    update public.bookings
    set customer_completed_at = coalesce(customer_completed_at, now()), updated_at = now()
    where id = p_booking_id;
  elsif v_booking.hrayfi_profile_id = auth.uid() then
    update public.bookings
    set hrayfi_completed_at = coalesce(hrayfi_completed_at, now()), updated_at = now()
    where id = p_booking_id;
  else
    raise exception 'Not authorized to complete this booking';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id;

  if v_booking.customer_completed_at is not null
     and v_booking.hrayfi_completed_at is not null then
    update public.bookings
    set status = 'completed', completed_at = now(), updated_at = now()
    where id = p_booking_id;

    update public.service_requests
    set status = 'completed', updated_at = now()
    where id = v_booking.request_id;
  end if;
end;
$$;

create or replace function public.create_review(
  p_booking_id uuid,
  p_rating integer,
  p_comment text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_booking public.bookings%rowtype;
  v_reviewee uuid;
  v_review_id uuid;
begin
  if p_rating not between 1 and 5 then
    raise exception 'Rating must be between 1 and 5';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id and status = 'completed';

  if v_booking.id is null then
    raise exception 'Only completed bookings can be reviewed';
  end if;

  if v_booking.customer_id = auth.uid() then
    v_reviewee := v_booking.hrayfi_profile_id;
  elsif v_booking.hrayfi_profile_id = auth.uid() then
    v_reviewee := v_booking.customer_id;
  else
    raise exception 'Not authorized to review this booking';
  end if;

  insert into public.reviews(
    booking_id, reviewer_id, reviewee_id, rating, comment
  )
  values (p_booking_id, auth.uid(), v_reviewee, p_rating, nullif(p_comment, ''))
  returning id into v_review_id;

  update public.hrayfi_profiles hp
  set rating_count = hp.rating_count + 1,
      rating_average = (
        (hp.rating_average * hp.rating_count + p_rating)::numeric
        / (hp.rating_count + 1)
      ),
      updated_at = now()
  where hp.profile_id = v_reviewee;

  return v_review_id;
end;
$$;

create or replace function public.settle_booking_commission(
  p_booking_id uuid,
  p_rate numeric default 0.1000
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_booking public.bookings%rowtype;
  v_offer public.offers%rowtype;
  v_commission_id uuid;
  v_amount numeric(14,2);
  v_balance numeric(14,2);
begin
  if not public.is_admin() then
    raise exception 'Only administrators may settle commissions';
  end if;
  if p_rate < 0 or p_rate > 1 then
    raise exception 'Invalid commission rate';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id and status = 'completed'
  for update;

  if v_booking.id is null then
    raise exception 'Completed booking not found';
  end if;

  select id into v_commission_id
  from public.commissions
  where booking_id = p_booking_id
    and status = 'settled'
  for update;

  if v_commission_id is not null then
    return v_commission_id;
  end if;

  select * into v_offer
  from public.offers
  where id = v_booking.offer_id;

  v_amount := round(v_offer.proposed_price * p_rate, 2);

  insert into public.commissions(
    booking_id, amount, rate, status, settled_at, settled_by
  )
  values (
    p_booking_id, v_amount, p_rate, 'settled', now(), auth.uid()
  )
  on conflict(booking_id) do update
  set amount = excluded.amount,
      rate = excluded.rate,
      status = 'settled',
      settled_at = now(),
      settled_by = auth.uid()
  returning id into v_commission_id;

  if v_amount > 0 then
    select balance into v_balance
    from public.wallet_accounts
    where profile_id = v_booking.hrayfi_profile_id
    for update;

    if v_balance is null then
      raise exception 'Hrayfi wallet not found';
    end if;
    if v_balance < v_amount then
      raise exception 'Insufficient Hrayfi wallet balance';
    end if;

    insert into public.wallet_transactions(
      wallet_account_id, type, amount, balance_after, booking_id,
      reference, created_by
    )
    values (
      v_booking.hrayfi_profile_id,
      'commission',
      -v_amount,
      v_balance - v_amount,
      p_booking_id,
      'booking_commission',
      auth.uid()
    );

    update public.wallet_accounts
    set balance = v_balance - v_amount,
        updated_at = now()
    where profile_id = v_booking.hrayfi_profile_id;
  end if;

  perform public.audit_admin_action(
    'settle_booking_commission',
    'commissions',
    v_commission_id,
    jsonb_build_object('booking_id', p_booking_id, 'amount', v_amount)
  );

  return v_commission_id;
end;
$$;

revoke all on function public.audit_admin_action(text, text, uuid, jsonb) from public, anon, authenticated;
revoke all on function public.approve_hrayfi_application(uuid) from public, anon, authenticated;
revoke all on function public.reject_hrayfi_application(uuid, text) from public, anon, authenticated;
revoke all on function public.create_service_request(uuid, uuid, text, text, double precision, double precision, text, integer, timestamptz) from public, anon;
revoke all on function public.publish_service_request(uuid) from public, anon;
revoke all on function public.cancel_service_request(uuid) from public, anon;
revoke all on function public.submit_offer(uuid, numeric, text, timestamptz) from public, anon;
revoke all on function public.withdraw_offer(uuid) from public, anon;
revoke all on function public.accept_service_offer(uuid) from public, anon;
revoke all on function public.confirm_booking(uuid) from public, anon;
revoke all on function public.start_booking(uuid) from public, anon;
revoke all on function public.complete_booking(uuid) from public, anon;
revoke all on function public.create_review(uuid, integer, text) from public, anon;
revoke all on function public.settle_booking_commission(uuid, numeric) from public, anon, authenticated;
revoke all on function public.cancel_booking(uuid, text) from public, anon;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant execute on function public.settle_booking_commission(uuid, numeric) to service_role';
  end if;
end;
$$;

grant execute on function public.approve_hrayfi_application(uuid) to authenticated;
grant execute on function public.reject_hrayfi_application(uuid, text) to authenticated;
grant execute on function public.create_service_request(uuid, uuid, text, text, double precision, double precision, text, integer, timestamptz) to authenticated;
grant execute on function public.publish_service_request(uuid) to authenticated;
grant execute on function public.cancel_service_request(uuid) to authenticated;
grant execute on function public.submit_offer(uuid, numeric, text, timestamptz) to authenticated;
grant execute on function public.withdraw_offer(uuid) to authenticated;
grant execute on function public.accept_service_offer(uuid) to authenticated;
grant execute on function public.confirm_booking(uuid) to authenticated;
grant execute on function public.start_booking(uuid) to authenticated;
grant execute on function public.complete_booking(uuid) to authenticated;
grant execute on function public.create_review(uuid, integer, text) to authenticated;
grant execute on function public.cancel_booking(uuid, text) to authenticated;
