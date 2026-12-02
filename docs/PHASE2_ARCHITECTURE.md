# FIXGAD Phase 2 Architecture

## Scope

Phase 2 provides the PostgreSQL marketplace foundation: identity, roles, Hrayfi approval,
service requests, offers, bookings, conversations, reviews, notifications, ledger balances,
reports, and audit records.

This phase does not connect to Supabase, apply migrations, create projects, process payments,
or modify `.env.local`. The SQL is for review and manual application to an approved test project.

## Trust model

- `auth.users.id` is the identity source.
- `profiles.role` is not used for authorization. Every authorization decision reads
  `public.user_roles`, never local client state or user metadata.
- `hrayfi_applications` is inserted by the applicant and updated only by trusted admin RPCs.
- `hrayfi_profiles.approved_at` is controlled by the `approve_hrayfi_application` function.
- `wallet_accounts.balance`, `wallet_transactions`, and `commissions` have no client mutation
  privileges or RLS write policy. Only trusted database functions or backend operations may
  create ledger entries.
- Database functions enforce lifecycle transitions and use `SECURITY DEFINER` only where the
  function is the narrow trusted operation boundary.
- No service-role key belongs in source, Expo environment variables, or the mobile bundle.

## Marketplace lifecycle

1. A customer creates a `draft` or `open` service request through `create_service_request`.
2. The customer publishes the request through `publish_service_request`.
3. Approved Hrayfis inside the configured radius and matching the trade/category may view and
   submit offers.
4. The customer accepts one offer through `accept_service_offer`.
5. Acceptance atomically rejects other offers, creates a booking, creates a conversation, and
   adds both participants.
6. The Hrayfi confirms, starts, and completes the booking. Both sides confirm completion.
7. The request becomes `completed`; the customer and Hrayfi may submit one review.
8. An admin/trusted backend can settle a commission through `settle_booking_commission`.

## Geographic matching

Initial Agadir presets are 2,000 m, 5,000 m, and 10,000 m. Hrayfi profiles and service areas use
PostGIS `geography(Point,4326)`. ST_DWithin performs meter-based matching.

If PostGIS is unavailable in the chosen approved project, stop and report that dependency before
manual migration.

## Migration files

1. `001_foundation.sql`: extensions, enums, update trigger, role and helper functions.
2. `002_schema.sql`: tables and indexes.
3. `003_rls.sql`: strict RLS policies and privilege boundaries.
4. `004_lifecycle_rpc.sql`: trusted lifecycle and wallet functions.
5. `005_agadir_seed.sql`: pilot categories, trades, mappings, and radius presets.

No migration is written as a destructive reset. Review all SQL before application.
