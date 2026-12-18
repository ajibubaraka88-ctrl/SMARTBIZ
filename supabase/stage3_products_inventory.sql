-- SmartBiz Stage 3: Products, inventory and stock movement history.
-- Run this AFTER the original SmartBiz Foundation schema.sql.
-- Safe to run again: tables/indexes/functions/policies are created idempotently.

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 120),
  sku text,
  category text,
  description text,
  cost_price numeric(14,2) not null default 0 check (cost_price >= 0),
  selling_price numeric(14,2) not null check (selling_price >= 0),
  quantity integer not null default 0 check (quantity >= 0),
  low_stock_threshold integer not null default 5 check (low_stock_threshold >= 0),
  unit text not null default 'piece',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists products_business_sku_unique
on public.products(business_id, lower(sku))
where sku is not null and length(trim(sku)) > 0;
create index if not exists products_business_name_idx on public.products(business_id, name);
create index if not exists products_business_active_idx on public.products(business_id, is_active);

create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  quantity_change integer not null check (quantity_change <> 0),
  reason text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists stock_movements_business_created_idx
on public.stock_movements(business_id, created_at desc);
create index if not exists stock_movements_product_idx on public.stock_movements(product_id);

alter table public.products enable row level security;
alter table public.stock_movements enable row level security;

drop policy if exists "Members can view products" on public.products;
create policy "Members can view products" on public.products
for select to authenticated using (public.is_business_member(business_id));
drop policy if exists "Members can add products" on public.products;
create policy "Members can add products" on public.products
for insert to authenticated with check (public.is_business_member(business_id));
drop policy if exists "Members can update products" on public.products;
create policy "Members can update products" on public.products
for update to authenticated using (public.is_business_member(business_id))
with check (public.is_business_member(business_id));

drop policy if exists "Members can view stock movements" on public.stock_movements;
create policy "Members can view stock movements" on public.stock_movements
for select to authenticated using (public.is_business_member(business_id));

grant select, insert, update on public.products to authenticated;
grant select on public.stock_movements to authenticated;

create or replace function public.adjust_product_stock(
  product_id_input uuid,
  quantity_change_input integer,
  reason_input text default 'Manual adjustment'
) returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  p_business_id uuid;
  new_quantity integer;
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'You must be logged in.'; end if;
  if quantity_change_input is null or quantity_change_input = 0 then
    raise exception 'Enter a non-zero stock adjustment.';
  end if;

  select p.business_id into p_business_id
  from public.products p
  where p.id = product_id_input and p.is_active = true
  for update;

  if p_business_id is null then raise exception 'Product not found.'; end if;
  if not public.is_business_member(p_business_id) then
    raise exception 'You do not have access to this business.';
  end if;

  update public.products
  set quantity = quantity + quantity_change_input, updated_at = now()
  where id = product_id_input
    and quantity + quantity_change_input >= 0
  returning quantity into new_quantity;

  if new_quantity is null then
    raise exception 'Not enough stock. Stock cannot become negative.';
  end if;

  insert into public.stock_movements(business_id, product_id, quantity_change, reason, created_by)
  values (p_business_id, product_id_input, quantity_change_input,
          coalesce(nullif(trim(reason_input), ''), 'Manual adjustment'), uid);

  return new_quantity;
end;
$$;

revoke all on function public.adjust_product_stock(uuid, integer, text) from public;
grant execute on function public.adjust_product_stock(uuid, integer, text) to authenticated;
