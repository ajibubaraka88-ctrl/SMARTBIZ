-- SmartBiz Stage 6: Seller shop profile management.
-- Run once in Supabase SQL Editor AFTER Stage 5 has completed successfully.
-- This migration does not modify products, inventory, sales, accounts or approvals.

create table if not exists public.seller_shops (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null unique references public.businesses(id) on delete cascade,
  seller_user_id uuid not null references auth.users(id) on delete cascade,
  shop_name text not null check (char_length(trim(shop_name)) between 1 and 120),
  slug text not null unique check (char_length(trim(slug)) between 1 and 80),
  category text not null,
  description text,
  phone text not null,
  email text,
  location text not null,
  logo_url text,
  shop_status text not null default 'ready' check (shop_status in ('ready')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists seller_shops_seller_user_idx on public.seller_shops(seller_user_id);
create index if not exists seller_shops_updated_idx on public.seller_shops(updated_at desc);
alter table public.seller_shops enable row level security;

drop policy if exists "Approved sellers and admins can view shop profiles" on public.seller_shops;
create policy "Approved sellers and admins can view shop profiles" on public.seller_shops
for select to authenticated
using (
  public.is_smartbiz_admin()
  or (seller_user_id = auth.uid() and public.is_business_member(business_id))
);

drop policy if exists "Approved sellers can create own shop profiles" on public.seller_shops;
create policy "Approved sellers can create own shop profiles" on public.seller_shops
for insert to authenticated
with check (
  seller_user_id = auth.uid()
  and public.is_business_member(business_id)
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.account_type = 'seller'
      and p.seller_status = 'approved'
  )
);

drop policy if exists "Approved sellers can update own shop profiles" on public.seller_shops;
create policy "Approved sellers can update own shop profiles" on public.seller_shops
for update to authenticated
using (
  seller_user_id = auth.uid()
  and public.is_business_member(business_id)
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.account_type = 'seller'
      and p.seller_status = 'approved'
  )
)
with check (
  seller_user_id = auth.uid()
  and public.is_business_member(business_id)
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.account_type = 'seller'
      and p.seller_status = 'approved'
  )
);

grant select, insert, update on public.seller_shops to authenticated;
revoke all on public.seller_shops from anon;

-- Public/anonymous access is intentionally not enabled in Stage 6.
-- Stage 7 will add controlled public discovery for approved shop profiles and products.
