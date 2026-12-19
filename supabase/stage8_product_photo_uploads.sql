-- SmartBiz: seller-uploaded product photos (Stage 8 add-on)
-- Run once in Supabase SQL Editor. Safe to run again.
-- Creates a public-read bucket; only the signed-in approved seller who owns a folder can upload/update/delete files there.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 5242880, array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Public can view SmartBiz product photos" on storage.objects;
create policy "Public can view SmartBiz product photos"
on storage.objects for select to anon, authenticated
using (bucket_id = 'product-images');

drop policy if exists "Approved sellers upload their own product photos" on storage.objects;
create policy "Approved sellers upload their own product photos"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'product-images'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.account_type = 'seller' and p.seller_status = 'approved')
);

drop policy if exists "Approved sellers update their own product photos" on storage.objects;
create policy "Approved sellers update their own product photos"
on storage.objects for update to authenticated
using (
  bucket_id = 'product-images'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.account_type = 'seller' and p.seller_status = 'approved')
)
with check (
  bucket_id = 'product-images'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.account_type = 'seller' and p.seller_status = 'approved')
);

drop policy if exists "Approved sellers delete their own product photos" on storage.objects;
create policy "Approved sellers delete their own product photos"
on storage.objects for delete to authenticated
using (
  bucket_id = 'product-images'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.account_type = 'seller' and p.seller_status = 'approved')
);
