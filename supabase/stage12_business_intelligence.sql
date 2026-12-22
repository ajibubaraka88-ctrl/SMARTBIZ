-- SmartBiz Stage 12: Business Intelligence & Marketplace Analytics
-- Run after Stage 11. Read-only analytics; existing business/order data is not changed.

create or replace function public.smartbiz_business_analytics(
  business_id_input uuid,
  days_input integer default 30
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  days_value integer := greatest(7, least(coalesce(days_input,30),365));
  result jsonb;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  if not public.is_business_member(business_id_input) then
    raise exception 'You do not have access to this business analytics.';
  end if;

  with pos_sales as (
    select s.id, s.total_amount, s.created_at
    from public.sales s
    where s.business_id=business_id_input and s.created_at >= now() - make_interval(days=>days_value)
  ), online_orders as (
    select o.id, (o.subtotal + coalesce(o.delivery_fee,0)) as total_amount, o.created_at,
           o.order_status, o.payment_status, o.customer_user_id
    from public.marketplace_orders o
    where o.business_id=business_id_input and o.created_at >= now() - make_interval(days=>days_value)
      and o.order_status <> 'cancelled'
  ), daily as (
    select d::date as day,
      coalesce((select sum(s.total_amount) from pos_sales s where s.created_at::date=d::date),0)
      + coalesce((select sum(o.total_amount) from online_orders o where o.created_at::date=d::date),0) as revenue
    from generate_series(current_date-(days_value-1),current_date,interval '1 day') d
  ), best as (
    select product_name, sum(units)::bigint units, sum(revenue)::numeric(14,2) revenue,
           sum(estimated_profit)::numeric(14,2) estimated_profit
    from (
      select si.product_name, si.quantity units, si.line_total revenue,
             (si.line_total-(si.unit_cost*si.quantity)) estimated_profit
      from public.sale_items si join public.sales s on s.id=si.sale_id
      where si.business_id=business_id_input and s.created_at >= now()-make_interval(days=>days_value)
      union all
      select oi.product_name, oi.quantity, oi.line_total,
             (oi.line_total-(coalesce(p.cost_price,0)*oi.quantity))
      from public.marketplace_order_items oi
      join public.marketplace_orders o on o.id=oi.order_id
      left join public.products p on p.id=oi.product_id
      where oi.business_id=business_id_input and o.created_at >= now()-make_interval(days=>days_value)
        and o.order_status <> 'cancelled'
    ) x group by product_name order by units desc, revenue desc limit 8
  ), repeat_customers as (
    select count(*)::bigint repeat_count from (
      select customer_user_id from online_orders group by customer_user_id having count(*)>1
    ) q
  )
  select jsonb_build_object(
    'period_days',days_value,
    'pos_revenue',coalesce((select sum(total_amount) from pos_sales),0),
    'marketplace_revenue',coalesce((select sum(total_amount) from online_orders),0),
    'pos_transactions',(select count(*) from pos_sales),
    'marketplace_orders',(select count(*) from online_orders),
    'paid_orders',(select count(*) from online_orders where payment_status='paid'),
    'pending_payments',(select count(*) from online_orders where payment_status='pending'),
    'active_products',(select count(*) from public.products where business_id=business_id_input and is_active=true),
    'low_stock',(select count(*) from public.products where business_id=business_id_input and is_active=true and quantity<=low_stock_threshold),
    'out_of_stock',(select count(*) from public.products where business_id=business_id_input and is_active=true and quantity=0),
    'unique_buyers',(select count(distinct customer_user_id) from online_orders),
    'repeat_buyers',(select repeat_count from repeat_customers),
    'estimated_profit',
      coalesce((select sum(si.line_total-(si.unit_cost*si.quantity)) from public.sale_items si join public.sales s on s.id=si.sale_id where si.business_id=business_id_input and s.created_at>=now()-make_interval(days=>days_value)),0)
      + coalesce((select sum(oi.line_total-(coalesce(p.cost_price,0)*oi.quantity)) from public.marketplace_order_items oi join public.marketplace_orders o on o.id=oi.order_id left join public.products p on p.id=oi.product_id where oi.business_id=business_id_input and o.created_at>=now()-make_interval(days=>days_value) and o.order_status<>'cancelled'),0),
    'daily',(select coalesce(jsonb_agg(jsonb_build_object('day',day,'revenue',revenue) order by day),'[]'::jsonb) from daily),
    'best_products',(select coalesce(jsonb_agg(to_jsonb(best)),'[]'::jsonb) from best),
    'order_statuses',(select coalesce(jsonb_object_agg(order_status,n),'{}'::jsonb) from (select order_status,count(*) n from online_orders group by order_status) q),
    'low_stock_products',(select coalesce(jsonb_agg(jsonb_build_object('name',name,'quantity',quantity,'threshold',low_stock_threshold) order by quantity,name),'[]'::jsonb) from (select name,quantity,low_stock_threshold from public.products where business_id=business_id_input and is_active=true and quantity<=low_stock_threshold order by quantity,name limit 10) q)
  ) into result;
  return result;
end;
$function$;

revoke all on function public.smartbiz_business_analytics(uuid,integer) from public;
grant execute on function public.smartbiz_business_analytics(uuid,integer) to authenticated;

create or replace function public.smartbiz_admin_marketplace_analytics(days_input integer default 30)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare days_value integer := greatest(7,least(coalesce(days_input,30),365)); result jsonb;
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then raise exception 'SmartBiz administrator access required.'; end if;
  select jsonb_build_object(
    'period_days',days_value,
    'orders',(select count(*) from public.marketplace_orders where created_at>=now()-make_interval(days=>days_value)),
    'revenue',(select coalesce(sum(subtotal+coalesce(delivery_fee,0)),0) from public.marketplace_orders where created_at>=now()-make_interval(days=>days_value) and order_status<>'cancelled'),
    'paid_orders',(select count(*) from public.marketplace_orders where created_at>=now()-make_interval(days=>days_value) and payment_status='paid'),
    'pending_payments',(select count(*) from public.marketplace_orders where created_at>=now()-make_interval(days=>days_value) and payment_status='pending'),
    'customers',(select count(*) from public.profiles where account_type='customer'),
    'approved_sellers',(select count(*) from public.profiles where account_type='seller' and seller_status='approved'),
    'pending_sellers',(select count(*) from public.profiles where account_type='seller' and seller_status='pending'),
    'active_products',(select count(*) from public.products where is_active=true and coalesce(is_published,false)=true),
    'reviews_pending',(select count(*) from public.product_reviews where status='pending'),
    'top_shops',(select coalesce(jsonb_agg(jsonb_build_object('shop',shop_name,'orders',orders,'revenue',revenue) order by revenue desc),'[]'::jsonb) from (select sh.shop_name,count(o.id) orders,coalesce(sum(o.subtotal+coalesce(o.delivery_fee,0)),0) revenue from public.seller_shops sh left join public.marketplace_orders o on o.business_id=sh.business_id and o.created_at>=now()-make_interval(days=>days_value) and o.order_status<>'cancelled' group by sh.shop_name order by revenue desc limit 8) q),
    'order_statuses',(select coalesce(jsonb_object_agg(order_status,n),'{}'::jsonb) from (select order_status,count(*) n from public.marketplace_orders where created_at>=now()-make_interval(days=>days_value) group by order_status) q)
  ) into result;
  return result;
end;
$function$;
revoke all on function public.smartbiz_admin_marketplace_analytics(integer) from public;
grant execute on function public.smartbiz_admin_marketplace_analytics(integer) to authenticated;

comment on function public.smartbiz_business_analytics(uuid,integer) is 'Read-only seller business intelligence; profit is estimated from recorded/current product costs.';
comment on function public.smartbiz_admin_marketplace_analytics(integer) is 'Read-only SmartBiz admin marketplace overview.';
