-- FIXGAD Phase 2 - 006: private request-photo storage remediation
-- Review only. Do not apply automatically.

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values (
  'customer-request-photos',
  'customer-request-photos',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict(id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists customer_request_photos_insert on storage.objects;
create policy customer_request_photos_insert
on storage.objects for insert to authenticated
with check (
  bucket_id = 'customer-request-photos'
  and (storage.foldername(name))[1] = 'private'
  and exists (
    select 1
    from public.service_requests sr
    where sr.id::text = (storage.foldername(name))[2]
      and sr.customer_id = auth.uid()
      and sr.status in ('draft', 'open')
  )
);

drop policy if exists customer_request_photos_select on storage.objects;
create policy customer_request_photos_select
on storage.objects for select to authenticated
using (
  bucket_id = 'customer-request-photos'
  and (storage.foldername(name))[1] = 'private'
  and (
    exists (
      select 1
      from public.service_requests sr
      where sr.id::text = (storage.foldername(name))[2]
        and sr.customer_id = auth.uid()
    )
    or exists (
      select 1
      from public.service_requests sr
      where sr.id::text = (storage.foldername(name))[2]
        and public.request_eligible_for_current_hrayfi(sr.id)
    )
    or public.is_admin()
  )
);

drop policy if exists customer_request_photos_delete on storage.objects;
create policy customer_request_photos_delete
on storage.objects for delete to authenticated
using (
  bucket_id = 'customer-request-photos'
  and (storage.foldername(name))[1] = 'private'
  and exists (
    select 1
    from public.service_requests sr
    where sr.id::text = (storage.foldername(name))[2]
      and sr.customer_id = auth.uid()
      and sr.status = 'draft'
  )
);
