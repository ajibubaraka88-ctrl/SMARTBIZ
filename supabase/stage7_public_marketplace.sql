-- SmartBiz Stage 7: Public marketplace and product discovery.
-- Run once in Supabase SQL Editor AFTER Stage 6.
-- Existing products remain private until the seller explicitly publishes them.

alter table public.products
  add column if not exists image_url text,
  add column if not exists is_published boolean not null default false;

create index if not exists products_public_marketplace_idx
  on public.products(is_published, is_active, category)
  where is_published = true and is_active = true;

-- A narrow SECURITY DEFINER helper checks approval without exposing profile records publicly.
create or replace function public.is_approved_smartbiz_seller(seller_user_id_input uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = seller_user_id_input
      and p.account_type = 'seller'
      and p.seller_status = 'approved'
  );
$$;
revoke all on function public.is_approved_smartbiz_seller(uuid) from public;
grant execute on function public.is_approved_smartbiz_seller(uuid) to anon, authenticated;

-- Approved seller shops may be read by marketplace visitors.
drop policy if exists "Public can view approved seller shops" on public.seller_shops;
create policy "Public can view approved seller shops" on public.seller_shops
for select to anon, authenticated
using (public.is_approved_smartbiz_seller(seller_shops.seller_user_id));

grant select on public.seller_shops to anon;

-- Only active products deliberately published by approved sellers with a saved shop profile are public.
drop policy if exists "Public can view published marketplace products" on public.products;
create policy "Public can view published marketplace products" on public.products
for select to anon, authenticated
using (
  is_active = true
  and is_published = true
  and exists (
    select 1
    from public.seller_shops s
    where s.business_id = products.business_id
      and public.is_approved_smartbiz_seller(s.seller_user_id)
  )
);

grant select on public.products to anon;

-- Sellers can only change publication details on products in their own business.
-- Existing Stage 3 member policies continue to protect insert/update operations.
