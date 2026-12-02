-- FIXGAD Phase 2 - 001: foundation types and helpers
-- Review only. Do not apply automatically.

create extension if not exists pgcrypto;
create extension if not exists postgis;

do $$ begin
  create type public.app_role as enum ('customer', 'hrayfi', 'admin');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.profile_status as enum ('active', 'suspended', 'deleted');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.hrayfi_application_status as enum ('draft', 'pending', 'approved', 'rejected');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.service_request_status as enum (
    'draft', 'open', 'offered', 'matched', 'cancelled', 'completed', 'expired'
  );
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.offer_status as enum ('submitted', 'accepted', 'rejected', 'withdrawn', 'expired');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.booking_status as enum (
    'pending', 'confirmed', 'in_progress', 'completed', 'cancelled', 'disputed'
  );
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.booking_party as enum ('customer', 'hrayfi');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.message_status as enum ('sent', 'edited', 'deleted');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.report_status as enum ('open', 'investigating', 'resolved', 'dismissed');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.wallet_entry_type as enum (
    'booking_credit', 'booking_debit', 'commission', 'refund', 'adjustment'
  );
exception when duplicate_object then null;
end $$;

