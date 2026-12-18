-- SmartBiz Stage 4: Sales management with atomic inventory deduction.
-- Run AFTER stage3_products_inventory.sql has completed successfully.
-- Safe to re-run: tables, indexes, policies and function are idempotently replaced.

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_name text,
  payment_method text not null check (payment_method in ('cash','mobile_money','bank_transfer','credit')),
  notes text,
  total_amount numeric(14,2) not null default 0 check (total_amount >= 0),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(14,2) not null check (unit_price >= 0),
  unit_cost numeric(14,2) not null check (unit_cost >= 0),
  line_total numeric(14,2) not null check (line_total >= 0),
  created_at timestamptz not null default now()
);

create index if not exists sales_business_created_idx on public.sales(business_id, created_at desc);
create index if not exists sale_items_sale_idx on public.sale_items(sale_id);
create index if not exists sale_items_business_created_idx on public.sale_items(business_id, created_at desc);

alter table public.sales enable row level security;
alter table public.sale_items enable row level security;

drop policy if exists "Members can view sales" on public.sales;
create policy "Members can view sales" on public.sales
for select to authenticated using (public.is_business_member(business_id));

drop policy if exists "Members can view sale items" on public.sale_items;
create policy "Members can view sale items" on public.sale_items
for select to authenticated using (public.is_business_member(business_id));

grant select on public.sales, public.sale_items to authenticated;
revoke insert, update, delete on public.sales, public.sale_items from anon, authenticated;

create or replace function public.record_business_sale(
  business_id_input uuid,
  customer_name_input text,
  payment_method_input text,
  notes_input text,
  items_input jsonb
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  uid uuid := auth.uid();
  sale_id_value uuid;
  item jsonb;
  product_id_value uuid;
  quantity_value integer;
  price_value numeric(14,2);
  product_row record;
  total_value numeric(14,2) := 0;
  line_value numeric(14,2);
begin
  if uid is null then raise exception 'You must be logged in.'; end if;
  if not public.is_business_member(business_id_input) then
    raise exception 'You do not have access to this business.';
  end if;
  if payment_method_input not in ('cash','mobile_money','bank_transfer','credit') then
    raise exception 'Choose a valid payment method.';
  end if;
  if items_input is null or jsonb_typeof(items_input) <> 'array'
     or jsonb_array_length(items_input) = 0 then
    raise exception 'A sale must contain at least one product.';
  end if;

  -- Validate and lock every requested product before creating any records.
  for item in select value from jsonb_array_elements(items_input)
  loop
    product_id_value := (item->>'product_id')::uuid;
    quantity_value := (item->>'quantity')::integer;
    price_value := (item->>'unit_price')::numeric;

    if quantity_value is null or quantity_value < 1 then
      raise exception 'Sale quantity must be a positive whole number.';
    end if;
    if price_value is null or price_value < 0 then
      raise exception 'Selling price cannot be negative.';
    end if;

    select p.id,p.business_id,p.name,p.quantity,p.cost_price
      into product_row
      from public.products p
     where p.id = product_id_value
       and p.business_id = business_id_input
       and p.is_active = true
     for update;

    if not found then raise exception 'A selected product was not found in this business.'; end if;
    if product_row.quantity < quantity_value then
      raise exception 'Not enough stock for %. Available: %, requested: %.',
        product_row.name, product_row.quantity, quantity_value;
    end if;
  end loop;

  insert into public.sales(business_id,customer_name,payment_method,notes,total_amount,created_by)
  values (business_id_input,nullif(trim(coalesce(customer_name_input,'')), ''),
          payment_method_input,nullif(trim(coalesce(notes_input,'')), ''),0,uid)
  returning id into sale_id_value;

  for item in select value from jsonb_array_elements(items_input)
  loop
    product_id_value := (item->>'product_id')::uuid;
    quantity_value := (item->>'quantity')::integer;
    price_value := (item->>'unit_price')::numeric;

    select p.id,p.name,p.quantity,p.cost_price
      into product_row
      from public.products p
     where p.id = product_id_value
       and p.business_id = business_id_input
       and p.is_active = true
     for update;

    -- Recheck after earlier items in this transaction (also handles duplicate product IDs).
    if product_row.quantity < quantity_value then
      raise exception 'Not enough stock for %. Available: %, requested: %.',
        product_row.name, product_row.quantity, quantity_value;
    end if;

    line_value := round(quantity_value * price_value, 2);
    update public.products
       set quantity = quantity - quantity_value, updated_at = now()
     where id = product_id_value;

    insert into public.sale_items(sale_id,business_id,product_id,product_name,quantity,unit_price,unit_cost,line_total)
    values (sale_id_value,business_id_input,product_id_value,product_row.name,
            quantity_value,price_value,product_row.cost_price,line_value);

    insert into public.stock_movements(business_id,product_id,quantity_change,reason,created_by)
    values (business_id_input,product_id_value,-quantity_value,
            'Sale ' || sale_id_value::text,uid);

    total_value := total_value + line_value;
  end loop;

  update public.sales set total_amount = total_value where id = sale_id_value;
  return sale_id_value;
end;
$function$;

revoke all on function public.record_business_sale(uuid,text,text,text,jsonb) from public;
grant execute on function public.record_business_sale(uuid,text,text,text,jsonb) to authenticated;
