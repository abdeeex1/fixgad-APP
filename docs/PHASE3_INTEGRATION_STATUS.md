# Phase 3 Integration Status

This document lists frontend integration boundaries that require approved
backend contracts. UI availability does not represent successful backend
integration or authorization.

## Authentication

- Supabase authentication is implemented.
- Hrayfi approval remains false until a backend-authoritative approval value is
  available.
- Frontend application state must not be used for authorization.

## Request marketplace

- Typed request draft boundaries exist in
  `src/services/marketplace.ts`.
- Authenticated request history reads the `service_requests` table.
- Request creation remains blocked until real category/trade IDs and authorized
  customer coordinates are available.
- Offers, booking lifecycle, cancellation, and completion are
  not connected.

## Hrayfi application

- The application UI preserves pending, under-review, approved, and rejected
  states in typed frontend structures.
- The frontend reads and submits pending application records through Supabase
  when configured.
- Document upload is not connected.
- Secure document storage and approval data remain backend work.

## Location and maps

- No map provider is configured and no API key is hardcoded.
- Current location, radius visualization, provider pins, and distance calculations
  require an approved map/location integration.

## Messaging

- Booking-specific conversation and attachment APIs are not connected.

## Earnings

- Balance, commission, transaction history, and earnings totals are unavailable.
- The UI intentionally does not provide sample financial values.

## Phase 4 marketplace

- Categories and category trades are loaded from Supabase.
- Customer request creation calls `create_service_request`.
- Foreground location and image selection use Expo permission APIs.
- Private photos use the `customer-request-photos` storage bucket.
- Hrayfi nearby missions are restricted by existing Supabase RLS eligibility.
- Hrayfi offer submission and withdrawal call backend RPCs.
- Customer offers are loaded and acceptance calls `accept_service_offer`.
- Estimated arrival was added as a review-only migration contract.
- Booking confirmation, start, completion, cancellation, and review RPCs are
  implemented in the database but are not fully exposed in dedicated frontend
  booking screens.

## Database

- No Supabase migrations or schemas were changed in Phase 3.
