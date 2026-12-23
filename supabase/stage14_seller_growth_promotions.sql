-- SmartBiz Stage 14: seller discount promotions and secure checkout pricing.
-- Run in Supabase SQL Editor after the Stage 13 migration.
create table if not exists public.smartbiz_promotions (
 id uuid primary key default gen_random_uuid(),
 business_id uuid not null references public.businesses(id) on delete cascade,
 product_id uuid not null references public.products(id) on delete cascade,
 seller_user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
 discount_type text not null check (discount_type in ('percent','fixed')),
 discount_value numeric(14,2) not null check (discount_value > 0),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 status text not null default 'active' check (status in ('active','paused','ended')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint smartbiz_promotion_period_check check (ends_at > starts_at),
 constraint smartbiz_promotion_percent_check check (discount_type <> 'percent' or discount_value <= 90)
);
create or replace function public.smartbiz_validate_promotion() returns trigger
language plpgsql security definer set search_path = '' as $function$
declare base_price numeric(14,2); product_business uuid;
begin
 select selling_price,business_id into base_price,product_business from public.products where id=new.product_id;
 if not found or product_business<>new.business_id then raise exception 'Choose a product belonging to this business.'; end if;
 if new.discount_type='fixed' and new.discount_value>=base_price then raise exception 'A fixed discount must be less than the product selling price.'; end if;
 if new.discount_type='percent' and new.discount_value>90 then raise exception 'Percentage discounts cannot exceed 90 percent.'; end if;
 new.updated_at:=now();
 return new;
end;$function$;
drop trigger if exists smartbiz_validate_promotion_trigger on public.smartbiz_promotions;
create trigger smartbiz_validate_promotion_trigger before insert or update on public.smartbiz_promotions for each row execute function public.smartbiz_validate_promotion();
create index if not exists smartbiz_promotions_product_active_idx on public.smartbiz_promotions(product_id,status,starts_at,ends_at);
create index if not exists smartbiz_promotions_business_idx on public.smartbiz_promotions(business_id,created_at desc);
alter table public.smartbiz_promotions enable row level security;
drop policy if exists "Public can view active current promotions" on public.smartbiz_promotions;
create policy "Public can view active current promotions" on public.smartbiz_promotions for select to anon,authenticated using (status='active' and starts_at<=now() and ends_at>now());
drop policy if exists "Business members manage own promotions" on public.smartbiz_promotions;
create policy "Business members manage own promotions" on public.smartbiz_promotions for all to authenticated using (public.is_business_member(business_id) or public.is_smartbiz_admin()) with check ((public.is_business_member(business_id) or public.is_smartbiz_admin()) and exists(select 1 from public.products p where p.id=product_id and p.business_id=smartbiz_promotions.business_id));
drop policy if exists "Admins view all promotions" on public.smartbiz_promotions;
create policy "Admins view all promotions" on public.smartbiz_promotions for select to authenticated using (public.is_smartbiz_admin());
grant select on public.smartbiz_promotions to anon,authenticated;
grant insert,update,delete on public.smartbiz_promotions to authenticated;

-- Rebuild checkout to calculate the live promotion on the server, never trusting a browser price.
create or replace function public.place_marketplace_orders(customer_name_input text,customer_phone_input text,delivery_address_input text,customer_notes_input text,payment_method_input text,items_input jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $function$
declare uid uuid:=auth.uid(); item jsonb; p record; product_id_value uuid; quantity_value integer; shop_business uuid; order_id_value uuid; order_number_value text; subtotal_value numeric(14,2); line_value numeric(14,2); result_orders jsonb:='[]'::jsonb; promo_discount numeric(14,2); final_price numeric(14,2);
begin
 if uid is null then raise exception 'Please sign in with a customer account to place an order.'; end if;
 if not exists(select 1 from public.profiles pr where pr.id=uid and pr.account_type='customer') then raise exception 'Only customer accounts can place marketplace orders.'; end if;
 if length(trim(coalesce(customer_name_input,'')))<2 then raise exception 'Enter your full name.'; end if;
 if length(trim(coalesce(customer_phone_input,'')))<5 then raise exception 'Enter a valid contact phone number.'; end if;
 if length(trim(coalesce(delivery_address_input,'')))<5 then raise exception 'Enter your delivery address.'; end if;
 if payment_method_input not in ('cash_on_delivery','mobile_money','bank_transfer') then raise exception 'Choose a valid payment method.'; end if;
 if items_input is null or jsonb_typeof(items_input)<>'array' or jsonb_array_length(items_input)=0 then raise exception 'Your cart is empty.'; end if;
 if jsonb_array_length(items_input)>50 then raise exception 'Your cart contains too many different products.'; end if;
 for item in select value from jsonb_array_elements(items_input) order by (value->>'product_id') loop
  product_id_value:=(item->>'product_id')::uuid; quantity_value:=(item->>'quantity')::integer;
  if quantity_value is null or quantity_value<1 or quantity_value>10000 then raise exception 'Enter a valid quantity for every product.'; end if;
  select pr.id,pr.business_id,pr.name,pr.quantity into p from public.products pr join public.seller_shops sh on sh.business_id=pr.business_id join public.profiles sp on sp.id=sh.seller_user_id where pr.id=product_id_value and pr.is_active=true and pr.is_published=true and sp.account_type='seller' and sp.seller_status='approved' for update of pr;
  if not found then raise exception 'A product in your cart is no longer available from an approved shop.'; end if;
  if p.quantity<quantity_value then raise exception 'Not enough stock for %. Available: %, requested: %.',p.name,p.quantity,quantity_value; end if;
 end loop;
 for shop_business in select distinct pr.business_id from public.products pr join jsonb_array_elements(items_input) j on pr.id=(j.value->>'product_id')::uuid order by pr.business_id loop
  subtotal_value:=0;
  for item in select value from jsonb_array_elements(items_input) loop
   product_id_value:=(item->>'product_id')::uuid; quantity_value:=(item->>'quantity')::integer;
   select id,name,image_url,selling_price,quantity into p from public.products where id=product_id_value and business_id=shop_business and is_active=true and is_published=true for update;
   if not found then continue; end if;
   if p.quantity<quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
   select case when promo.discount_type='percent' then p.selling_price*promo.discount_value/100 else promo.discount_value end into promo_discount from public.smartbiz_promotions promo where promo.product_id=p.id and promo.business_id=shop_business and promo.status='active' and promo.starts_at<=now() and promo.ends_at>now() order by promo.created_at desc limit 1;
   final_price:=greatest(0,round(p.selling_price-coalesce(promo_discount,0),2)); subtotal_value:=subtotal_value+round(final_price*quantity_value,2);
  end loop;
  if subtotal_value=0 then continue; end if;
  order_number_value:='SB-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  insert into public.marketplace_orders(order_number,customer_user_id,business_id,customer_name,customer_phone,delivery_address,customer_notes,payment_method,subtotal) values(order_number_value,uid,shop_business,trim(customer_name_input),trim(customer_phone_input),trim(delivery_address_input),nullif(trim(coalesce(customer_notes_input,'')),''),payment_method_input,subtotal_value) returning id into order_id_value;
  for item in select value from jsonb_array_elements(items_input) loop
   product_id_value:=(item->>'product_id')::uuid; quantity_value:=(item->>'quantity')::integer;
   select id,name,image_url,selling_price,quantity into p from public.products where id=product_id_value and business_id=shop_business and is_active=true and is_published=true for update;
   if not found then continue; end if;
   if p.quantity<quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
   select case when promo.discount_type='percent' then p.selling_price*promo.discount_value/100 else promo.discount_value end into promo_discount from public.smartbiz_promotions promo where promo.product_id=p.id and promo.business_id=shop_business and promo.status='active' and promo.starts_at<=now() and promo.ends_at>now() order by promo.created_at desc limit 1;
   final_price:=greatest(0,round(p.selling_price-coalesce(promo_discount,0),2)); line_value:=round(final_price*quantity_value,2);
   update public.products set quantity=quantity-quantity_value,updated_at=now() where id=product_id_value;
   insert into public.marketplace_order_items(order_id,business_id,product_id,product_name,image_url,quantity,unit_price,line_total) values(order_id_value,shop_business,product_id_value,p.name,p.image_url,quantity_value,final_price,line_value);
   insert into public.stock_movements(business_id,product_id,quantity_change,reason,created_by) values(shop_business,product_id_value,-quantity_value,'Marketplace order '||order_number_value,uid);
  end loop;
  result_orders:=result_orders||jsonb_build_array(jsonb_build_object('order_id',order_id_value,'order_number',order_number_value,'business_id',shop_business,'subtotal',subtotal_value));
 end loop;
 if result_orders='[]'::jsonb then raise exception 'No valid products were found in your cart.'; end if;
 return result_orders;
end;$function$;
revoke all on function public.place_marketplace_orders(text,text,text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_orders(text,text,text,text,text,jsonb) to authenticated;
