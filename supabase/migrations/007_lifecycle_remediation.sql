-- FIXGAD Phase 2 - 007: lifecycle and privilege remediation
-- Review only. Do not apply automatically.

revoke update (status) on public.profiles from authenticated;
revoke update (status) on public.service_requests from authenticated;
revoke update (status) on public.offers from authenticated;
revoke update (status) on public.bookings from authenticated;
revoke update (title, body, payload, type, profile_id)
  on public.notifications from authenticated;
grant update(read_at) on public.notifications to authenticated;

revoke update (
  approved_at, approved_by, rating_average, rating_count
) on public.hrayfi_profiles from authenticated;
revoke update (
  status, reviewed_by, reviewed_at, rejection_reason
) on public.hrayfi_applications from authenticated;

create unique index if not exists wallet_commission_booking_unique
  on public.wallet_transactions(booking_id)
  where type = 'commission' and booking_id is not null;

revoke all on function public.audit_admin_action(text, text, uuid, jsonb)
  from public, anon, authenticated;
revoke all on function public.approve_hrayfi_application(uuid)
  from public, anon;
revoke all on function public.reject_hrayfi_application(uuid, text)
  from public, anon;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'revoke all on function public.settle_booking_commission(uuid, numeric) from public, anon, authenticated';
    execute 'grant execute on function public.settle_booking_commission(uuid, numeric) to service_role';
  else
    revoke all on function public.settle_booking_commission(uuid, numeric)
      from public, anon, authenticated;
  end if;
end;
$$;
