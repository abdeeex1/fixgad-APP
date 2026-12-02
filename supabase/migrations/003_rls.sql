-- FIXGAD Phase 2 - 003: strict RLS and least-privilege grants
-- Review only. Do not apply automatically.

create or replace function public.is_conversation_participant(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_admin() or exists (
    select 1
    from public.conversation_participants cp
    where cp.conversation_id = p_conversation_id
      and cp.profile_id = auth.uid()
  );
$$;

create or replace function public.request_eligible_for_current_hrayfi(p_request_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_admin() or exists (
    select 1
    from public.service_requests sr
    join public.hrayfi_profiles hp on hp.profile_id = auth.uid()
    where sr.id = p_request_id
      and sr.status in ('open', 'offered')
      and hp.approved_at is not null
      and sr.location is not null
      and exists (
        select 1
        from public.hrayfi_service_areas sa
        where sa.hrayfi_profile_id = hp.profile_id
          and sa.is_active
          and st_dwithin(sa.center, sr.location, least(sa.radius_meters, sr.preferred_radius_meters))
          and (sa.category_id is null or sa.category_id = sr.category_id)
          and (sa.trade_id is null or sa.trade_id = sr.trade_id)
      )
  );
$$;

revoke all on function public.is_conversation_participant(uuid) from public, anon;
revoke all on function public.request_eligible_for_current_hrayfi(uuid) from public, anon;
grant execute on function public.is_conversation_participant(uuid) to authenticated;
grant execute on function public.request_eligible_for_current_hrayfi(uuid) to authenticated;

alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.customer_profiles enable row level security;
alter table public.hrayfi_applications enable row level security;
alter table public.hrayfi_profiles enable row level security;
alter table public.categories enable row level security;
alter table public.trades enable row level security;
alter table public.category_trades enable row level security;
alter table public.hrayfi_service_areas enable row level security;
alter table public.geographic_radius_presets enable row level security;
alter table public.service_requests enable row level security;
alter table public.service_request_photos enable row level security;
alter table public.offers enable row level security;
alter table public.bookings enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_participants enable row level security;
alter table public.messages enable row level security;
alter table public.reviews enable row level security;
alter table public.notifications enable row level security;
alter table public.wallet_accounts enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.commissions enable row level security;
alter table public.reports enable row level security;
alter table public.admin_audit_logs enable row level security;

-- Profiles and roles
create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_admin());
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy user_roles_select on public.user_roles for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());

create policy customer_profiles_select on public.customer_profiles for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());
create policy customer_profiles_insert on public.customer_profiles for insert to authenticated
  with check (profile_id = auth.uid());
create policy customer_profiles_update on public.customer_profiles for update to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

create policy hrayfi_applications_select on public.hrayfi_applications for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());
create policy hrayfi_applications_insert on public.hrayfi_applications for insert to authenticated
  with check (profile_id = auth.uid() and status = 'pending');

create policy hrayfi_profiles_select on public.hrayfi_profiles for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());
create policy hrayfi_profiles_update on public.hrayfi_profiles for update to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

-- Public catalog
create policy categories_select on public.categories for select to anon, authenticated using (is_active);
create policy trades_select on public.trades for select to anon, authenticated using (is_active);
create policy category_trades_select on public.category_trades for select to anon, authenticated using (true);
create policy radius_presets_select on public.geographic_radius_presets for select to anon, authenticated using (true);

-- Hrayfi geographic setup
create policy service_area_select on public.hrayfi_service_areas for select to authenticated
  using (hrayfi_profile_id = auth.uid() or public.is_admin());
create policy service_area_insert on public.hrayfi_service_areas for insert to authenticated
  with check (
    hrayfi_profile_id = auth.uid()
    and public.is_approved_hrayfi()
  );
create policy service_area_update on public.hrayfi_service_areas for update to authenticated
  using (hrayfi_profile_id = auth.uid() and public.is_approved_hrayfi())
  with check (hrayfi_profile_id = auth.uid());
create policy service_area_delete on public.hrayfi_service_areas for delete to authenticated
  using (hrayfi_profile_id = auth.uid() and public.is_approved_hrayfi());

-- Private customer requests and eligible Hrayfi discovery
create policy requests_customer_select on public.service_requests for select to authenticated
  using (customer_id = auth.uid() or public.request_eligible_for_current_hrayfi(id) or public.is_admin());
create policy requests_customer_insert on public.service_requests for insert to authenticated
  with check (
    customer_id = auth.uid()
    and status = 'draft'
  );
create policy requests_customer_update on public.service_requests for update to authenticated
  using (customer_id = auth.uid() and status = 'draft')
  with check (customer_id = auth.uid());

create policy request_photos_customer_insert on public.service_request_photos for insert to authenticated
  with check (
    uploaded_by = auth.uid()
    and exists (
      select 1 from public.service_requests sr
      where sr.id = request_id
        and sr.customer_id = auth.uid()
        and sr.status in ('draft', 'open')
    )
  );
create policy request_photos_select on public.service_request_photos for select to authenticated
  using (
    exists (
      select 1 from public.service_requests sr
      where sr.id = request_id
        and (
          sr.customer_id = auth.uid()
          or public.request_eligible_for_current_hrayfi(sr.id)
        )
    )
    or public.is_admin()
  );
create policy request_photos_delete on public.service_request_photos for delete to authenticated
  using (
    uploaded_by = auth.uid()
    and exists (
      select 1 from public.service_requests sr
      where sr.id = request_id
        and sr.customer_id = auth.uid()
        and sr.status = 'draft'
    )
  );

-- Offers
create policy offers_select on public.offers for select to authenticated
  using (
    public.is_admin()
    or hrayfi_profile_id = auth.uid()
    or exists (
      select 1 from public.service_requests sr
      where sr.id = request_id and sr.customer_id = auth.uid()
    )
  );
create policy offers_insert on public.offers for insert to authenticated
  with check (
    hrayfi_profile_id = auth.uid()
    and public.is_approved_hrayfi()
    and public.request_eligible_for_current_hrayfi(request_id)
  );

-- Bookings
create policy bookings_select on public.bookings for select to authenticated
  using (
    customer_id = auth.uid()
    or hrayfi_profile_id = auth.uid()
    or public.is_admin()
  );

-- Conversations and messages
create policy conversations_select on public.conversations for select to authenticated
  using (public.is_conversation_participant(id) or public.is_admin());

create policy conversation_participants_select on public.conversation_participants for select to authenticated
  using (
    public.is_conversation_participant(conversation_id)
  );

create policy messages_select on public.messages for select to authenticated
  using (public.is_conversation_participant(conversation_id) or public.is_admin());
create policy messages_insert on public.messages for insert to authenticated
  with check (
    sender_id = auth.uid()
    and public.is_conversation_participant(conversation_id)
  );

-- Reviews
create policy reviews_select on public.reviews for select to authenticated
  using (true);
create policy reviews_insert on public.reviews for insert to authenticated
  with check (
    reviewer_id = auth.uid()
    and reviewee_id <> auth.uid()
    and (
      exists (
        select 1
        from public.bookings b
        where b.id = booking_id
          and b.customer_id = auth.uid()
          and b.status = 'completed'
          and b.hrayfi_profile_id = reviewee_id
      )
      or exists (
        select 1
        from public.bookings b
        where b.id = booking_id
          and b.hrayfi_profile_id = auth.uid()
          and b.status = 'completed'
          and b.customer_id = reviewee_id
      )
    )
  );

-- Notifications
create policy notifications_select on public.notifications for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());
create policy notifications_update on public.notifications for update to authenticated
  using (profile_id = auth.uid())
  with check (profile_id = auth.uid());

-- Wallets and financial records: read only for participants
create policy wallet_accounts_select on public.wallet_accounts for select to authenticated
  using (profile_id = auth.uid() or public.is_admin());

create policy wallet_transactions_select on public.wallet_transactions for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.wallet_accounts wa
      where wa.profile_id = wallet_account_id
        and wa.profile_id = auth.uid()
    )
  );

create policy commissions_select on public.commissions for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.bookings b
      where b.id = booking_id
        and (b.customer_id = auth.uid() or b.hrayfi_profile_id = auth.uid())
    )
  );

-- Reports
create policy reports_insert on public.reports for insert to authenticated
  with check (reporter_id = auth.uid());
create policy reports_select on public.reports for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());
create policy reports_update on public.reports for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Audit logs
create policy admin_audit_logs_select on public.admin_audit_logs for select to authenticated
  using (public.is_admin());

-- Least-privilege table privileges
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

grant select on public.categories, public.trades, public.category_trades,
  public.geographic_radius_presets to anon, authenticated;

grant select on public.profiles, public.user_roles, public.customer_profiles,
  public.hrayfi_applications, public.hrayfi_profiles, public.hrayfi_service_areas,
  public.service_requests, public.service_request_photos, public.offers,
  public.bookings, public.conversations, public.conversation_participants,
  public.messages, public.reviews, public.notifications, public.wallet_accounts,
  public.wallet_transactions, public.commissions, public.reports to authenticated;

grant insert, update on public.profiles to authenticated;
grant insert, update on public.customer_profiles to authenticated;
grant insert on public.hrayfi_applications to authenticated;
grant update on public.hrayfi_profiles to authenticated;
grant insert, update, delete on public.hrayfi_service_areas to authenticated;
grant insert, update on public.service_requests to authenticated;
grant insert, delete on public.service_request_photos to authenticated;
grant insert on public.offers to authenticated;
grant insert on public.messages to authenticated;
grant insert on public.reviews to authenticated;
grant update(read_at) on public.notifications to authenticated;
grant insert on public.reports to authenticated;

-- Protected columns that clients must never control
revoke update (
  approved_at, approved_by, rating_average, rating_count
) on public.hrayfi_profiles from authenticated;
revoke update (
  status, reviewed_by, reviewed_at, rejection_reason
) on public.hrayfi_applications from authenticated;
revoke update (status) on public.profiles from authenticated;
revoke update (status) on public.service_requests from authenticated;
revoke update (status) on public.offers from authenticated;
revoke update (status) on public.bookings from authenticated;
revoke update (
  title, body, payload, type, profile_id
) on public.notifications from authenticated;
revoke insert, update, delete on public.wallet_accounts from anon, authenticated;
revoke insert, update, delete on public.wallet_transactions from anon, authenticated;
revoke insert, update, delete on public.commissions from anon, authenticated;
revoke insert, update, delete on public.user_roles from anon, authenticated;
revoke insert, update, delete on public.admin_audit_logs from anon, authenticated;
