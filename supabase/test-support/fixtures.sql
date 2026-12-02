-- FIXGAD disposable pgTAP fixtures
-- Run inside a transaction that is rolled back by the test suite.

do $$
declare
  c_customer_a constant uuid := '11111111-1111-1111-1111-111111111111';
  c_customer_b constant uuid := '22222222-2222-2222-2222-222222222222';
  c_unapproved constant uuid := '33333333-3333-3333-3333-333333333333';
  c_approved constant uuid := '44444444-4444-4444-4444-444444444444';
  c_admin constant uuid := '55555555-5555-5555-5555-555555555555';
  v_category uuid;
  v_trade uuid;
  v_request_a uuid;
  v_request_b uuid;
  v_offer uuid;
  v_booking uuid;
  v_conversation uuid;
  v_pending_request uuid;
  v_confirmed_request uuid;
  v_in_progress_request uuid;
begin
  insert into auth.users(id, email, aud, role)
  values
    (c_customer_a, 'customer-a@example.test', 'authenticated', 'authenticated'),
    (c_customer_b, 'customer-b@example.test', 'authenticated', 'authenticated'),
    (c_unapproved, 'unapproved@example.test', 'authenticated', 'authenticated'),
    (c_approved, 'approved@example.test', 'authenticated', 'authenticated'),
    (c_admin, 'admin@example.test', 'authenticated', 'authenticated')
  on conflict(id) do update set email = excluded.email;

  insert into public.profiles(id, full_name, locale)
  values
    (c_customer_a, 'Customer A', 'en'),
    (c_customer_b, 'Customer B', 'en'),
    (c_unapproved, 'Unapproved Hrayfi', 'fr'),
    (c_approved, 'Approved Hrayfi', 'ar'),
    (c_admin, 'Test Admin', 'en')
  on conflict(id) do update set
    full_name = excluded.full_name,
    locale = excluded.locale;

  insert into public.customer_profiles(profile_id) values
    (c_customer_a),
    (c_customer_b)
  on conflict(profile_id) do nothing;

  insert into public.user_roles(profile_id, role)
  values
    (c_customer_a, 'customer'),
    (c_customer_b, 'customer'),
    (c_unapproved, 'customer'),
    (c_approved, 'customer'),
    (c_approved, 'hrayfi'),
    (c_admin, 'customer'),
    (c_admin, 'admin')
  on conflict(profile_id, role) do nothing;

  insert into public.admin_department_roles(profile_id, role, assigned_by)
  values (c_admin, 'owner', c_admin)
  on conflict(profile_id, role) do nothing;

  insert into public.hrayfi_applications(profile_id, status)
  values
    (c_unapproved, 'pending'),
    (c_approved, 'approved')
  on conflict(profile_id) do update set status = excluded.status;

  insert into public.hrayfi_profiles(
    profile_id, location, radius_meters, is_available, approved_at, approved_by
  )
  values
    (
      c_approved,
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      5000,
      true,
      now(),
      c_admin
    )
  on conflict(profile_id) do update set
    location = excluded.location,
    radius_meters = excluded.radius_meters,
    is_available = excluded.is_available,
    approved_at = excluded.approved_at,
    approved_by = excluded.approved_by;

  insert into public.hrayfi_profiles(profile_id, is_available)
  values (c_unapproved, false)
  on conflict(profile_id) do nothing;

  insert into public.hrayfi_service_areas(
    hrayfi_profile_id, trade_id, center, radius_meters, is_active
  )
  select c_approved,
         t.id,
         st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
         5000,
         true
  from public.trades t
  where t.slug = 'electrician'
  on conflict do nothing;

  select id into v_category from public.categories where slug = 'electrical';
  select id into v_trade from public.trades where slug = 'electrician';

  insert into public.service_requests(
    id, customer_id, category_id, trade_id, title, description, status,
    location, address_text, preferred_radius_meters
  )
  values
    (
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
      c_customer_a,
      v_category,
      v_trade,
      'Customer A electrical request',
      'Fixture request for Customer A',
      'open',
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      'Agadir fixture A',
      5000
    ),
    (
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
      c_customer_b,
      v_category,
      v_trade,
      'Customer B electrical request',
      'Fixture request for Customer B',
      'open',
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      'Agadir fixture B',
      5000
    )
  on conflict(id) do update set
    status = excluded.status,
    location = excluded.location;

  v_request_a := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
  v_request_b := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';

  insert into public.offers(
    id, request_id, hrayfi_profile_id, status, proposed_price, message
  )
  values
    (
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
      v_request_a,
      c_approved,
      'submitted',
      400,
      'Fixture offer'
    )
  on conflict(id) do update set
    status = excluded.status,
    proposed_price = excluded.proposed_price;

  v_offer := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';

  v_pending_request := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1';
  v_confirmed_request := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee2';
  v_in_progress_request := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee3';

  insert into public.service_requests(
    id, customer_id, category_id, trade_id, title, description, status,
    location, address_text, preferred_radius_meters
  )
  values
    (
      v_pending_request, c_customer_a, v_category, v_trade,
      'Pending cancellation fixture', 'Pending booking fixture',
      'matched',
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      'Agadir pending fixture', 5000
    ),
    (
      v_confirmed_request, c_customer_a, v_category, v_trade,
      'Confirmed lifecycle fixture', 'Confirmed booking fixture',
      'matched',
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      'Agadir confirmed fixture', 5000
    ),
    (
      v_in_progress_request, c_customer_a, v_category, v_trade,
      'In-progress completion fixture', 'In-progress booking fixture',
      'matched',
      st_setsrid(st_makepoint(-9.60664, 30.42018), 4326)::geography,
      'Agadir in-progress fixture', 5000
    )
  on conflict(id) do update set status = excluded.status;

  insert into public.offers(
    id, request_id, hrayfi_profile_id, status, proposed_price
  )
  values
    ('ffffffff-ffff-ffff-ffff-ffffffffff1', v_pending_request, c_approved, 'accepted', 300),
    ('ffffffff-ffff-ffff-ffff-ffffffffff2', v_confirmed_request, c_approved, 'accepted', 350),
    ('ffffffff-ffff-ffff-ffff-ffffffffff3', v_in_progress_request, c_approved, 'accepted', 450)
  on conflict(id) do update set status = excluded.status;

  insert into public.bookings(
    id, request_id, offer_id, customer_id, hrayfi_profile_id, status
  )
  values
    (
      'gggggggg-gggg-gggg-gggg-ggggggggggg1',
      v_pending_request,
      'ffffffff-ffff-ffff-ffff-ffffffffff1',
      c_customer_a,
      c_approved,
      'pending'
    ),
    (
      'gggggggg-gggg-gggg-gggg-ggggggggggg2',
      v_confirmed_request,
      'ffffffff-ffff-ffff-ffff-ffffffffff2',
      c_customer_a,
      c_approved,
      'pending'
    ),
    (
      'gggggggg-gggg-gggg-gggg-ggggggggggg3',
      v_in_progress_request,
      'ffffffff-ffff-ffff-ffff-ffffffffff3',
      c_customer_a,
      c_approved,
      'in_progress'
    )
  on conflict(id) do update set status = excluded.status;

  insert into public.bookings(
    id, request_id, offer_id, customer_id, hrayfi_profile_id, status
  )
  values
    (
      'cccccccc-cccc-cccc-cccc-ccccccccccc1',
      v_request_a,
      v_offer,
      c_customer_a,
      c_approved,
      'completed'
    )
  on conflict(id) do update set
    status = excluded.status;

  v_booking := 'cccccccc-cccc-cccc-cccc-ccccccccccc1';

  update public.bookings
  set status = 'completed',
      customer_completed_at = coalesce(customer_completed_at, now()),
      hrayfi_completed_at = coalesce(hrayfi_completed_at, now()),
      completed_at = coalesce(completed_at, now())
  where id = v_booking;

  insert into public.conversations(id, booking_id)
  values (
    'dddddddd-dddd-dddd-dddd-ddddddddddd1',
    v_booking
  )
  on conflict(id) do update set booking_id = excluded.booking_id;
  v_conversation := 'dddddddd-dddd-dddd-dddd-ddddddddddd1';

  insert into public.conversation_participants(conversation_id, profile_id)
  values
    (v_conversation, c_customer_a),
    (v_conversation, c_approved)
  on conflict do nothing;

  insert into public.messages(conversation_id, sender_id, body)
  values (
    v_conversation,
    c_customer_a,
    'Fixture private customer-Hrayfi message'
  );

  insert into public.reviews(
    booking_id, reviewer_id, reviewee_id, rating, comment
  )
  values (
    v_booking,
    c_customer_a,
    c_approved,
    5,
    'Existing fixture review'
  )
  on conflict(booking_id, reviewer_id) do nothing;

  update public.wallet_accounts
  set balance = 1000
  where profile_id = c_approved;

  insert into storage.buckets(
    id, name, public, file_size_limit, allowed_mime_types
  )
  values (
    'customer-request-photos',
    'customer-request-photos',
    false,
    10485760,
    array['image/jpeg', 'image/png', 'image/webp']
  )
  on conflict(id) do update set public = false;

  insert into storage.objects(
    bucket_id, name
  )
  values (
    'customer-request-photos',
    'private/' || v_request_a::text || '/fixture.jpg'
  )
  on conflict do nothing;
end;
$$;
