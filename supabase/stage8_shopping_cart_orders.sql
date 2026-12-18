-- SmartBiz Stage 8: Shopping cart checkout and seller order management.
-- Run ONCE in Supabase SQL Editor after Stage 7. Safe to re-run.

create table if not exists public.marketplace_orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  customer_user_id uuid not null references auth.users(id) on delete restrict,
  business_id uuid not null references public.businesses(id) on delete restrict,
  customer_name text not null,
  customer_phone text not null,
  delivery_address text not null,
  customer_notes text,
  payment_method text not null check (payment_method in ('cash_on_delivery','mobile_money','bank_transfer')),
  payment_status text not null default 'pending' check (payment_status in ('pending','paid','failed','refunded')),
  order_status text not null default 'placed' check (order_status in ('placed','confirmed','processing','ready_for_delivery','completed','cancelled')),
  subtotal numeric(14,2) not null check (subtotal >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.marketplace_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.marketplace_orders(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  product_name text not null,
  image_url text,
  quantity integer not null check (quantity > 0),
  unit_price numeric(14,2) not null check (unit_price >= 0),
  line_total numeric(14,2) not null check (line_total >= 0),
  created_at timestamptz not null default now()
);

create index if not exists marketplace_orders_customer_idx on public.marketplace_orders(customer_user_id, created_at desc);
create index if not exists marketplace_orders_business_idx on public.marketplace_orders(business_id, created_at desc);
create index if not exists marketplace_order_items_order_idx on public.marketplace_order_items(order_id);
create index if not exists marketplace_order_items_business_idx on public.marketplace_order_items(business_id);

alter table public.marketplace_orders enable row level security;
alter table public.marketplace_order_items enable row level security;

drop policy if exists "Customers and relevant sellers can view marketplace orders" on public.marketplace_orders;
create policy "Customers and relevant sellers can view marketplace orders" on public.marketplace_orders
for select to authenticated using (customer_user_id = auth.uid() or public.is_business_member(business_id) or public.is_smartbiz_admin());

drop policy if exists "Customers and relevant sellers can view marketplace order items" on public.marketplace_order_items;
create policy "Customers and relevant sellers can view marketplace order items" on public.marketplace_order_items
for select to authenticated using (
  exists (select 1 from public.marketplace_orders o where o.id = order_id and (o.customer_user_id = auth.uid() or public.is_business_member(o.business_id) or public.is_smartbiz_admin()))
);

grant select on public.marketplace_orders, public.marketplace_order_items to authenticated;
revoke insert, update, delete on public.marketplace_orders, public.marketplace_order_items from anon, authenticated;

-- One order is created per shop so each seller manages only their own fulfilment.
-- All requested stock is locked and validated before any order is committed.
create or replace function public.place_marketplace_orders(
  customer_name_input text,
  customer_phone_input text,
  delivery_address_input text,
  customer_notes_input text,
  payment_method_input text,
  items_input jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  uid uuid := auth.uid();
  item jsonb;
  p record;
  product_id_value uuid;
  quantity_value integer;
  shop_business uuid;
  order_id_value uuid;
  order_number_value text;
  subtotal_value numeric(14,2);
  line_value numeric(14,2);
  result_orders jsonb := '[]'::jsonb;
  business_ids uuid[];
begin
  if uid is null then raise exception 'Please sign in with a customer account to place an order.'; end if;
  if not exists (select 1 from public.profiles pr where pr.id = uid and pr.account_type = 'customer') then
    raise exception 'Only customer accounts can place marketplace orders.';
  end if;
  if length(trim(coalesce(customer_name_input,''))) < 2 then raise exception 'Enter your full name.'; end if;
  if length(trim(coalesce(customer_phone_input,''))) < 5 then raise exception 'Enter a valid contact phone number.'; end if;
  if length(trim(coalesce(delivery_address_input,''))) < 5 then raise exception 'Enter your delivery address.'; end if;
  if payment_method_input not in ('cash_on_delivery','mobile_money','bank_transfer') then raise exception 'Choose a valid payment method.'; end if;
  if items_input is null or jsonb_typeof(items_input) <> 'array' or jsonb_array_length(items_input) = 0 then raise exception 'Your cart is empty.'; end if;
  if jsonb_array_length(items_input) > 50 then raise exception 'Your cart contains too many different products.'; end if;

  -- Lock in stable product-id order to reduce concurrent checkout deadlocks.
  for item in select value from jsonb_array_elements(items_input) order by (value->>'product_id')
  loop
    product_id_value := (item->>'product_id')::uuid;
    quantity_value := (item->>'quantity')::integer;
    if quantity_value is null or quantity_value < 1 or quantity_value > 10000 then raise exception 'Enter a valid quantity for every product.'; end if;
    select pr.id,pr.business_id,pr.name,pr.image_url,pr.selling_price,pr.quantity,pr.is_active,pr.is_published,
           sh.shop_name,sh.seller_user_id
      into p
      from public.products pr
      join public.seller_shops sh on sh.business_id = pr.business_id
      join public.profiles sp on sp.id = sh.seller_user_id
     where pr.id = product_id_value
       and pr.is_active = true and pr.is_published = true
       and sp.account_type = 'seller' and sp.seller_status = 'approved'
     for update of pr;
    if not found then raise exception 'A product in your cart is no longer available from an approved shop.'; end if;
    if p.quantity < quantity_value then raise exception 'Not enough stock for %. Available: %, requested: %.',p.name,p.quantity,quantity_value; end if;
  end loop;

  select array_agg(distinct (value->>'product_id')::uuid) into business_ids from jsonb_array_elements(items_input);
  -- Build a distinct ordered list of shops from the selected products.
  for shop_business in
    select distinct pr.business_id
      from public.products pr
      join jsonb_array_elements(items_input) j on pr.id = (j.value->>'product_id')::uuid
     order by pr.business_id
  loop
    subtotal_value := 0;
    for item in select value from jsonb_array_elements(items_input)
    loop
      product_id_value := (item->>'product_id')::uuid;
      quantity_value := (item->>'quantity')::integer;
      select id,name,image_url,selling_price,quantity into p
      from public.products where id = product_id_value and business_id = shop_business and is_active = true and is_published = true
      for update;
      if not found then continue; end if;
      if p.quantity < quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
      subtotal_value := subtotal_value + round(p.selling_price * quantity_value,2);
    end loop;
    if subtotal_value = 0 then continue; end if;
    order_number_value := 'SB-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
    insert into public.marketplace_orders(order_number,customer_user_id,business_id,customer_name,customer_phone,delivery_address,customer_notes,payment_method,subtotal)
    values(order_number_value,uid,shop_business,trim(customer_name_input),trim(customer_phone_input),trim(delivery_address_input),nullif(trim(coalesce(customer_notes_input,'')),''),payment_method_input,subtotal_value)
    returning id into order_id_value;

    for item in select value from jsonb_array_elements(items_input)
    loop
      product_id_value := (item->>'product_id')::uuid;
      quantity_value := (item->>'quantity')::integer;
      select id,name,image_url,selling_price,quantity into p
      from public.products where id = product_id_value and business_id = shop_business and is_active = true and is_published = true
      for update;
      if not found then continue; end if;
      if p.quantity < quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
      line_value := round(p.selling_price * quantity_value,2);
      update public.products set quantity = quantity - quantity_value, updated_at = now() where id = product_id_value;
      insert into public.marketplace_order_items(order_id,business_id,product_id,product_name,image_url,quantity,unit_price,line_total)
      values(order_id_value,shop_business,product_id_value,p.name,p.image_url,quantity_value,p.selling_price,line_value);
      insert into public.stock_movements(business_id,product_id,quantity_change,reason,created_by)
      values(shop_business,product_id_value,-quantity_value,'Marketplace order ' || order_number_value,uid);
    end loop;
    result_orders := result_orders || jsonb_build_array(jsonb_build_object('order_id',order_id_value,'order_number',order_number_value,'business_id',shop_business,'subtotal',subtotal_value));
  end loop;
  if result_orders = '[]'::jsonb then raise exception 'No valid products were found in your cart.'; end if;
  return result_orders;
end;
$function$;
revoke all on function public.place_marketplace_orders(text,text,text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_orders(text,text,text,text,text,jsonb) to authenticated;

create or replace function public.update_marketplace_order_status(order_id_input uuid, new_status_input text)
returns void language plpgsql security definer set search_path = ''
as $function$
declare order_business uuid;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  if new_status_input not in ('confirmed','processing','ready_for_delivery','completed','cancelled') then raise exception 'Invalid order status.'; end if;
  select business_id into order_business from public.marketplace_orders where id = order_id_input for update;
  if order_business is null then raise exception 'Order not found.'; end if;
  if not (public.is_business_member(order_business) or public.is_smartbiz_admin()) then raise exception 'You cannot update this order.'; end if;
  update public.marketplace_orders set order_status = new_status_input, updated_at = now() where id = order_id_input;
end;
$function$;
revoke all on function public.update_marketplace_order_status(uuid,text) from public;
grant execute on function public.update_marketplace_order_status(uuid,text) to authenticated;
