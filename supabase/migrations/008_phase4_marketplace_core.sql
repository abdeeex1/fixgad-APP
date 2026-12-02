-- FIXGAD Phase 4 - marketplace core additions
-- Review only. Do not apply automatically.

alter table public.offers
  add column if not exists estimated_arrival_at timestamptz;

create or replace function public.submit_offer(
  p_request_id uuid,
  p_proposed_price numeric,
  p_message text default null,
  p_valid_until timestamptz default null,
  p_estimated_arrival_at timestamptz default null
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
  if p_estimated_arrival_at is not null
     and p_estimated_arrival_at < now() then
    raise exception 'Estimated arrival cannot be in the past';
  end if;
  if not public.request_eligible_for_current_hrayfi(p_request_id) then
    raise exception 'Request is not eligible for this Hrayfi';
  end if;

  insert into public.offers(
    request_id,
    hrayfi_profile_id,
    proposed_price,
    message,
    valid_until,
    estimated_arrival_at
  )
  values (
    p_request_id,
    auth.uid(),
    p_proposed_price,
    nullif(p_message, ''),
    p_valid_until,
    p_estimated_arrival_at
  )
  on conflict(request_id, hrayfi_profile_id) do update
  set proposed_price = excluded.proposed_price,
      message = excluded.message,
      valid_until = excluded.valid_until,
      estimated_arrival_at = excluded.estimated_arrival_at,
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

revoke all on function public.submit_offer(
  uuid, numeric, text, timestamptz, timestamptz
) from public, anon;
grant execute on function public.submit_offer(
  uuid, numeric, text, timestamptz, timestamptz
) to authenticated;
