-- SmartBiz Stage 18: Admin & Marketplace Control
-- Run once in Supabase SQL Editor AFTER Stage 17. Safe to re-run.
-- All sensitive changes are performed through admin-only SECURITY DEFINER functions.

-- Account controls. Keep account_type and existing seller approval workflow intact.
alter table public.profiles add column if not exists is_suspended boolean not null default false;
alter table public.profiles add column if not exists suspended_at timestamptz;
alter table public.profiles add column if not exists suspension_reason text;

-- Product moderation flag. Sellers cannot change this flag through the client.
alter table public.products add column if not exists admin_hidden boolean not null default false;
create index if not exists products_admin_hidden_idx on public.products(admin_hidden, created_at desc);

-- Sellers and ordinary users cannot alter the administrator moderation flag.
create or replace function public.smartbiz_guard_admin_product_visibility()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.admin_hidden is distinct from old.admin_hidden and not public.is_smartbiz_admin() then
    raise exception 'Only SmartBiz administrators can change product moderation visibility.';
  end if;
  return new;
end; $$;
drop trigger if exists smartbiz_guard_admin_product_visibility on public.products;
create trigger smartbiz_guard_admin_product_visibility before update of admin_hidden on public.products
for each row execute function public.smartbiz_guard_admin_product_visibility();

-- Marketplace reports submitted by signed-in customers.
create table if not exists public.marketplace_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_user_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('product','seller','order','other')),
  target_id uuid,
  reason text not null check (char_length(trim(reason)) between 5 and 1500),
  status text not null default 'open' check (status in ('open','investigating','resolved','dismissed')),
  admin_notes text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists marketplace_reports_status_created_idx on public.marketplace_reports(status,created_at desc);
alter table public.marketplace_reports enable row level security;
drop policy if exists "Users submit marketplace reports" on public.marketplace_reports;
create policy "Users submit marketplace reports" on public.marketplace_reports
for insert to authenticated with check (reporter_user_id=auth.uid() and status='open');
drop policy if exists "Reporters and admins read reports" on public.marketplace_reports;
create policy "Reporters and admins read reports" on public.marketplace_reports
for select to authenticated using (reporter_user_id=auth.uid() or public.is_smartbiz_admin());
grant select,insert on public.marketplace_reports to authenticated;
revoke update,delete on public.marketplace_reports from anon,authenticated;

-- Immutable-style audit trail for important admin actions (admins can read; writes via RPC only).
create table if not exists public.admin_activity_log (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references public.profiles(id) on delete restrict,
  action text not null,
  target_type text not null,
  target_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists admin_activity_log_created_idx on public.admin_activity_log(created_at desc);
alter table public.admin_activity_log enable row level security;
drop policy if exists "Admins read activity log" on public.admin_activity_log;
create policy "Admins read activity log" on public.admin_activity_log for select to authenticated using(public.is_smartbiz_admin());
grant select on public.admin_activity_log to authenticated;
revoke insert,update,delete on public.admin_activity_log from anon,authenticated;

-- Admin-only visibility for operational records.
drop policy if exists "Admins view all products for moderation" on public.products;
create policy "Admins view all products for moderation" on public.products for select to authenticated using(public.is_smartbiz_admin());
drop policy if exists "Admins view all seller shops" on public.seller_shops;
create policy "Admins view all seller shops" on public.seller_shops for select to authenticated using(public.is_smartbiz_admin());
drop policy if exists "Admins view all profiles" on public.profiles;
create policy "Admins view all profiles" on public.profiles for select to authenticated using(public.is_smartbiz_admin());

-- Public listing access now respects the administrator's hide decision and suspended sellers.
create or replace function public.is_approved_smartbiz_seller(seller_user_id_input uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.profiles p where p.id=seller_user_id_input
    and p.account_type='seller' and p.seller_status='approved' and p.is_suspended=false);
$$;
revoke all on function public.is_approved_smartbiz_seller(uuid) from public;
grant execute on function public.is_approved_smartbiz_seller(uuid) to anon,authenticated;

drop policy if exists "Public can view published marketplace products" on public.products;
create policy "Public can view published marketplace products" on public.products
for select to anon,authenticated using (
  is_active=true and is_published=true and admin_hidden=false and exists(
    select 1 from public.seller_shops s where s.business_id=products.business_id
      and public.is_approved_smartbiz_seller(s.seller_user_id)
  )
);

-- A suspended customer cannot submit new marketplace orders.
create or replace function public.place_marketplace_orders(
  customer_name_input text, customer_phone_input text, delivery_address_input text,
  customer_notes_input text, payment_method_input text, items_input jsonb
) returns jsonb language plpgsql security definer set search_path = '' as $function$
declare
  uid uuid := auth.uid(); item jsonb; p record; product_id_value uuid; quantity_value integer;
  shop_business uuid; order_id_value uuid; order_number_value text; subtotal_value numeric(14,2);
  line_value numeric(14,2); result_orders jsonb := '[]'::jsonb;
begin
  if uid is null then raise exception 'Please sign in with a customer account to place an order.'; end if;
  if not exists(select 1 from public.profiles pr where pr.id=uid and pr.account_type='customer' and pr.is_suspended=false) then
    raise exception 'Your customer account is suspended or is not eligible to place orders.';
  end if;
  if length(trim(coalesce(customer_name_input,'')))<2 then raise exception 'Enter your full name.'; end if;
  if length(trim(coalesce(customer_phone_input,'')))<5 then raise exception 'Enter a valid contact phone number.'; end if;
  if length(trim(coalesce(delivery_address_input,'')))<5 then raise exception 'Enter your delivery address.'; end if;
  if payment_method_input not in ('cash_on_delivery','mobile_money','bank_transfer') then raise exception 'Choose a valid payment method.'; end if;
  if items_input is null or jsonb_typeof(items_input)<>'array' or jsonb_array_length(items_input)=0 then raise exception 'Your cart is empty.'; end if;
  if jsonb_array_length(items_input)>50 then raise exception 'Your cart contains too many different products.'; end if;
  for item in select value from jsonb_array_elements(items_input) order by (value->>'product_id') loop
    product_id_value := (item->>'product_id')::uuid; quantity_value := (item->>'quantity')::integer;
    if quantity_value is null or quantity_value<1 or quantity_value>10000 then raise exception 'Enter a valid quantity for every product.'; end if;
    select pr.id,pr.business_id,pr.name,pr.quantity into p from public.products pr
      join public.seller_shops sh on sh.business_id=pr.business_id
      join public.profiles sp on sp.id=sh.seller_user_id
      where pr.id=product_id_value and pr.is_active=true and pr.is_published=true and pr.admin_hidden=false
        and sp.account_type='seller' and sp.seller_status='approved' and sp.is_suspended=false for update of pr;
    if not found then raise exception 'A product in your cart is no longer available from an approved shop.'; end if;
    if p.quantity<quantity_value then raise exception 'Not enough stock for %. Available: %, requested: %.',p.name,p.quantity,quantity_value; end if;
  end loop;
  for shop_business in select distinct pr.business_id from public.products pr
    join jsonb_array_elements(items_input) j on pr.id=(j.value->>'product_id')::uuid order by pr.business_id loop
    subtotal_value:=0;
    for item in select value from jsonb_array_elements(items_input) loop
      product_id_value:=(item->>'product_id')::uuid; quantity_value:=(item->>'quantity')::integer;
      select id,name,image_url,selling_price,quantity into p from public.products
        where id=product_id_value and business_id=shop_business and is_active=true and is_published=true and admin_hidden=false for update;
      if not found then continue; end if;
      if p.quantity<quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
      subtotal_value:=subtotal_value+round(p.selling_price*quantity_value,2);
    end loop;
    if subtotal_value=0 then continue; end if;
    order_number_value:='SB-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
    insert into public.marketplace_orders(order_number,customer_user_id,business_id,customer_name,customer_phone,delivery_address,customer_notes,payment_method,subtotal)
      values(order_number_value,uid,shop_business,trim(customer_name_input),trim(customer_phone_input),trim(delivery_address_input),nullif(trim(coalesce(customer_notes_input,'')),''),payment_method_input,subtotal_value) returning id into order_id_value;
    for item in select value from jsonb_array_elements(items_input) loop
      product_id_value:=(item->>'product_id')::uuid; quantity_value:=(item->>'quantity')::integer;
      select id,name,image_url,selling_price,quantity into p from public.products
        where id=product_id_value and business_id=shop_business and is_active=true and is_published=true and admin_hidden=false for update;
      if not found then continue; end if;
      if p.quantity<quantity_value then raise exception 'Not enough stock for %. Please refresh your cart.',p.name; end if;
      line_value:=round(p.selling_price*quantity_value,2);
      update public.products set quantity=quantity-quantity_value,updated_at=now() where id=product_id_value;
      insert into public.marketplace_order_items(order_id,business_id,product_id,product_name,image_url,quantity,unit_price,line_total)
        values(order_id_value,shop_business,product_id_value,p.name,p.image_url,quantity_value,p.selling_price,line_value);
      insert into public.stock_movements(business_id,product_id,quantity_change,reason,created_by)
        values(shop_business,product_id_value,-quantity_value,'Marketplace order '||order_number_value,uid);
    end loop;
    result_orders:=result_orders||jsonb_build_array(jsonb_build_object('order_id',order_id_value,'order_number',order_number_value,'business_id',shop_business,'subtotal',subtotal_value));
  end loop;
  if result_orders='[]'::jsonb then raise exception 'No valid products were found in your cart.'; end if;
  return result_orders;
end; $function$;
revoke all on function public.place_marketplace_orders(text,text,text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_orders(text,text,text,text,text,jsonb) to authenticated;

-- Admin actions. Each action validates admin rights and writes an audit entry.
create or replace function public.smartbiz_admin_set_account_suspension(user_id_input uuid, suspend_input boolean, reason_input text default null)
returns void language plpgsql security definer set search_path = '' as $function$
declare target public.profiles%rowtype;
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then raise exception 'Only SmartBiz administrators can manage accounts.'; end if;
  if user_id_input=auth.uid() then raise exception 'You cannot suspend your own administrator account.'; end if;
  select * into target from public.profiles where id=user_id_input for update;
  if not found then raise exception 'Account not found.'; end if;
  if target.account_type='admin' then raise exception 'Administrator accounts cannot be suspended here.'; end if;
  update public.profiles set is_suspended=suspend_input,
    suspended_at=case when suspend_input then now() else null end,
    suspension_reason=case when suspend_input then nullif(trim(coalesce(reason_input,'')),'') else null end,
    updated_at=now() where id=user_id_input;
  insert into public.admin_activity_log(admin_user_id,action,target_type,target_id,details)
    values(auth.uid(),case when suspend_input then 'account_suspended' else 'account_reactivated' end,'profile',user_id_input,
      jsonb_build_object('account_type',target.account_type,'reason',nullif(trim(coalesce(reason_input,'')),'')));
end; $function$;
revoke all on function public.smartbiz_admin_set_account_suspension(uuid,boolean,text) from public;
grant execute on function public.smartbiz_admin_set_account_suspension(uuid,boolean,text) to authenticated;

create or replace function public.smartbiz_admin_moderate_product(product_id_input uuid, hide_input boolean, reason_input text default null)
returns void language plpgsql security definer set search_path = '' as $function$
declare bid uuid; pname text;
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then raise exception 'Only SmartBiz administrators can moderate products.'; end if;
  select business_id,name into bid,pname from public.products where id=product_id_input for update;
  if not found then raise exception 'Product not found.'; end if;
  update public.products set admin_hidden=hide_input,updated_at=now() where id=product_id_input;
  insert into public.admin_activity_log(admin_user_id,action,target_type,target_id,details)
    values(auth.uid(),case when hide_input then 'product_hidden' else 'product_restored' end,'product',product_id_input,
      jsonb_build_object('product_name',pname,'business_id',bid,'reason',nullif(trim(coalesce(reason_input,'')),'')));
end; $function$;
revoke all on function public.smartbiz_admin_moderate_product(uuid,boolean,text) from public;
grant execute on function public.smartbiz_admin_moderate_product(uuid,boolean,text) to authenticated;

create or replace function public.smartbiz_admin_review_report(report_id_input uuid, status_input text, notes_input text default null)
returns void language plpgsql security definer set search_path = '' as $function$
declare old_status text;
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then raise exception 'Only SmartBiz administrators can review reports.'; end if;
  if status_input not in ('investigating','resolved','dismissed','open') then raise exception 'Invalid report status.'; end if;
  select status into old_status from public.marketplace_reports where id=report_id_input for update;
  if not found then raise exception 'Report not found.'; end if;
  update public.marketplace_reports set status=status_input,admin_notes=nullif(trim(coalesce(notes_input,'')),''),reviewed_by=auth.uid(),reviewed_at=now() where id=report_id_input;
  insert into public.admin_activity_log(admin_user_id,action,target_type,target_id,details)
    values(auth.uid(),'report_'||status_input,'report',report_id_input,jsonb_build_object('previous_status',old_status,'notes',nullif(trim(coalesce(notes_input,'')),'')));
end; $function$;
revoke all on function public.smartbiz_admin_review_report(uuid,text,text) from public;
grant execute on function public.smartbiz_admin_review_report(uuid,text,text) to authenticated;

-- Ensure suspended sellers are not accepted by the existing checkout flow or public shop lookup.
-- Seller approval state remains unchanged, so reactivation restores their previous approval.
select 'SmartBiz Stage 18 Admin & Marketplace Control: migration completed.' as status;
