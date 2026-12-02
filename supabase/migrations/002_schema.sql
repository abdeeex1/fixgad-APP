-- FIXGAD Phase 2 - 002: marketplace schema
-- Review only. Do not apply automatically.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  avatar_url text,
  locale text not null default 'en'
    check (locale in ('ar', 'fr', 'en')),
  status public.profile_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_roles (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  role public.app_role not null,
  granted_at timestamptz not null default now(),
  granted_by uuid references public.profiles(id),
  unique(profile_id, role)
);

create table public.customer_profiles (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  preferred_language text not null default 'en'
    check (preferred_language in ('ar', 'fr', 'en')),
  billing_address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.hrayfi_applications (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles(id) on delete cascade,
  status public.hrayfi_application_status not null default 'pending',
  motivation text,
  identity_document_url text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.hrayfi_profiles (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  bio text,
  years_experience integer check (years_experience >= 0),
  location geography(Point,4326),
  radius_meters integer not null default 5000
    check (radius_meters in (2000, 5000, 10000)),
  is_available boolean not null default false,
  approved_at timestamptz,
  approved_by uuid references public.profiles(id),
  rating_average numeric(3,2) not null default 0
    check (rating_average between 0 and 5),
  rating_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name_en text not null,
  name_fr text not null,
  name_ar text not null,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.trades (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name_en text not null,
  name_fr text not null,
  name_ar text not null,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.category_trades (
  category_id uuid not null references public.categories(id) on delete cascade,
  trade_id uuid not null references public.trades(id) on delete cascade,
  primary key (category_id, trade_id)
);

create table public.hrayfi_service_areas (
  id uuid primary key default gen_random_uuid(),
  hrayfi_profile_id uuid not null references public.hrayfi_profiles(profile_id) on delete cascade,
  category_id uuid references public.categories(id),
  trade_id uuid references public.trades(id),
  center geography(Point,4326) not null,
  radius_meters integer not null check (radius_meters in (2000, 5000, 10000)),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (category_id is not null or trade_id is not null)
);

create table public.geographic_radius_presets (
  radius_meters integer primary key,
  label_en text not null,
  label_fr text not null,
  label_ar text not null,
  is_default boolean not null default false
);

create table public.service_requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  category_id uuid not null references public.categories(id),
  trade_id uuid not null references public.trades(id),
  title text not null,
  description text not null,
  status public.service_request_status not null default 'draft',
  location geography(Point,4326),
  address_text text,
  preferred_radius_meters integer not null default 5000
    check (preferred_radius_meters in (2000, 5000, 10000)),
  scheduled_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint request_location_required_when_published
    check (status = 'draft' or location is not null)
);

create table public.service_request_photos (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id) on delete cascade,
  storage_path text not null,
  uploaded_by uuid not null references public.profiles(id),
  mime_type text,
  created_at timestamptz not null default now(),
  unique(request_id, storage_path)
);

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id),
  hrayfi_profile_id uuid not null references public.hrayfi_profiles(profile_id),
  status public.offer_status not null default 'submitted',
  proposed_price numeric(12,2) not null check (proposed_price >= 0),
  message text,
  valid_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(request_id, hrayfi_profile_id)
);

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references public.service_requests(id),
  offer_id uuid not null unique references public.offers(id),
  customer_id uuid not null references public.profiles(id),
  hrayfi_profile_id uuid not null references public.hrayfi_profiles(profile_id),
  status public.booking_status not null default 'pending',
  scheduled_at timestamptz,
  confirmed_at timestamptz,
  started_at timestamptz,
  customer_completed_at timestamptz,
  hrayfi_completed_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  cancellation_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table public.conversation_participants (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, profile_id)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (length(body) between 1 and 5000),
  status public.message_status not null default 'sent',
  created_at timestamptz not null default now(),
  edited_at timestamptz
);

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id),
  reviewer_id uuid not null references public.profiles(id),
  reviewee_id uuid not null references public.profiles(id),
  rating integer not null check (rating between 1 and 5),
  comment text,
  created_at timestamptz not null default now(),
  unique(booking_id, reviewer_id)
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  type text not null,
  payload jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.wallet_accounts (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  balance numeric(14,2) not null default 0,
  currency text not null default 'MAD',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (balance >= 0)
);

create table public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  wallet_account_id uuid not null references public.wallet_accounts(profile_id),
  type public.wallet_entry_type not null,
  amount numeric(14,2) not null check (amount <> 0),
  balance_after numeric(14,2) not null,
  booking_id uuid references public.bookings(id),
  reference text,
  metadata jsonb not null default '{}'::jsonb,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.commissions (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id),
  amount numeric(14,2) not null check (amount >= 0),
  rate numeric(5,4) not null check (rate >= 0 and rate <= 1),
  status text not null default 'pending'
    check (status in ('pending', 'settled', 'refunded', 'void')),
  settled_at timestamptz,
  settled_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create unique index wallet_commission_booking_unique
  on public.wallet_transactions(booking_id)
  where type = 'commission' and booking_id is not null;

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  reported_profile_id uuid references public.profiles(id),
  booking_id uuid references public.bookings(id),
  subject text not null,
  description text not null,
  status public.report_status not null default 'open',
  assigned_admin_id uuid references public.profiles(id),
  resolution text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.profiles(id),
  action text not null,
  target_table text,
  target_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  ip_address inet,
  created_at timestamptz not null default now()
);

create index profiles_status_idx on public.profiles(status);
create index hrayfi_application_profile_status_idx on public.hrayfi_applications(profile_id, status);
create index hrayfi_profiles_location_idx on public.hrayfi_profiles using gist(location);
create index hrayfi_service_areas_center_idx on public.hrayfi_service_areas using gist(center);
create index service_requests_customer_status_idx on public.service_requests(customer_id, status);
create index service_requests_location_idx on public.service_requests using gist(location);
create index offers_request_status_idx on public.offers(request_id, status);
create index bookings_customer_status_idx on public.bookings(customer_id, status);
create index bookings_hrayfi_status_idx on public.bookings(hrayfi_profile_id, status);
create index messages_conversation_created_idx on public.messages(conversation_id, created_at);
create index notifications_profile_read_idx on public.notifications(profile_id, read_at);
create index wallet_transactions_wallet_created_idx on public.wallet_transactions(wallet_account_id, created_at);
create index reports_status_created_idx on public.reports(status, created_at);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger customer_profiles_updated_at before update on public.customer_profiles
  for each row execute function public.set_updated_at();
create trigger hrayfi_applications_updated_at before update on public.hrayfi_applications
  for each row execute function public.set_updated_at();
create trigger hrayfi_profiles_updated_at before update on public.hrayfi_profiles
  for each row execute function public.set_updated_at();
create trigger categories_updated_at before update on public.categories
  for each row execute function public.set_updated_at();
create trigger trades_updated_at before update on public.trades
  for each row execute function public.set_updated_at();
create trigger hrayfi_service_areas_updated_at before update on public.hrayfi_service_areas
  for each row execute function public.set_updated_at();
create trigger service_requests_updated_at before update on public.service_requests
  for each row execute function public.set_updated_at();
create trigger offers_updated_at before update on public.offers
  for each row execute function public.set_updated_at();
create trigger bookings_updated_at before update on public.bookings
  for each row execute function public.set_updated_at();
create trigger wallet_accounts_updated_at before update on public.wallet_accounts
  for each row execute function public.set_updated_at();
create trigger reports_updated_at before update on public.reports
  for each row execute function public.set_updated_at();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.user_roles ur
    where ur.profile_id = auth.uid()
      and ur.role = 'admin'
  );
$$;

create or replace function public.has_role(required_role public.app_role)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.user_roles ur
    where ur.profile_id = auth.uid()
      and ur.role = required_role
  );
$$;

create or replace function public.is_approved_hrayfi()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.hrayfi_profiles hp
    join public.user_roles ur
      on ur.profile_id = hp.profile_id
     and ur.role = 'hrayfi'
    where hp.profile_id = auth.uid()
      and hp.approved_at is not null
  );
$$;

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.is_admin() from public, anon;
revoke all on function public.has_role(public.app_role) from public, anon;
revoke all on function public.is_approved_hrayfi() from public, anon;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.has_role(public.app_role) to authenticated;
grant execute on function public.is_approved_hrayfi() to authenticated;

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_locale text;
begin
  v_locale := lower(coalesce(nullif(trim(new.raw_user_meta_data->>'locale'), ''), 'en'));
  if v_locale not in ('ar', 'fr', 'en') then
    v_locale := 'en';
  end if;

  insert into public.profiles(id, locale)
  values (
    new.id,
    v_locale
  )
  on conflict(id) do nothing;

  insert into public.customer_profiles(profile_id)
  values (new.id)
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

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();
