-- SmartBiz Stage 13: Customer wishlist
create table if not exists public.smartbiz_wishlist (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint smartbiz_wishlist_user_product_unique unique(user_id,product_id)
);
create index if not exists smartbiz_wishlist_user_created_idx
  on public.smartbiz_wishlist(user_id,created_at desc);
alter table public.smartbiz_wishlist enable row level security;
drop policy if exists "Customers read own wishlist" on public.smartbiz_wishlist;
create policy "Customers read own wishlist" on public.smartbiz_wishlist
for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Customers save own wishlist items" on public.smartbiz_wishlist;
create policy "Customers save own wishlist items" on public.smartbiz_wishlist
for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Customers remove own wishlist items" on public.smartbiz_wishlist;
create policy "Customers remove own wishlist items" on public.smartbiz_wishlist
for delete to authenticated using (auth.uid() = user_id);
grant select,insert,delete on public.smartbiz_wishlist to authenticated;
