-- SmartBiz Stage 12 Predictive Intelligence Upgrade
-- Additive/read-only analytics. Does not alter orders, sales, stock, or product records.
-- Run after the original Stage 12 business intelligence migration.

create or replace function public.smartbiz_business_predictive_insights(
  business_id_input uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  result jsonb;
begin
  if auth.uid() is null then
    raise exception 'Please sign in.';
  end if;
  if not public.is_business_member(business_id_input) then
    raise exception 'You do not have access to this business intelligence.';
  end if;

  with daily_revenue as (
    select d::date as day,
      coalesce((
        select sum(s.total_amount)
        from public.sales s
        where s.business_id = business_id_input
          and s.created_at >= d::date
          and s.created_at < d::date + interval '1 day'
      ),0)
      + coalesce((
        select sum(o.subtotal + coalesce(o.delivery_fee,0))
        from public.marketplace_orders o
        where o.business_id = business_id_input
          and o.created_at >= d::date
          and o.created_at < d::date + interval '1 day'
          and o.order_status <> 'cancelled'
      ),0) as revenue
    from generate_series(current_date - 27, current_date, interval '1 day') d
  ),
  forecast_stats as (
    select
      coalesce(avg(revenue) filter (where day >= current_date - 6),0)::numeric(14,2) recent_avg,
      coalesce(avg(revenue) filter (where day between current_date - 13 and current_date - 7),0)::numeric(14,2) previous_avg,
      coalesce(avg(revenue),0)::numeric(14,2) avg_28,
      count(*) filter (where revenue > 0)::integer active_days
    from daily_revenue
  ),
  sales_forecast as (
    select
      recent_avg,
      previous_avg,
      avg_28,
      active_days,
      case when previous_avg > 0 then
        greatest(0.5, least(1.5, recent_avg / previous_avg))
      else 1.0 end as trend_factor
    from forecast_stats
  ),
  sold_units as (
    select si.product_id, sum(si.quantity)::numeric as units
    from public.sale_items si
    join public.sales s on s.id = si.sale_id
    where si.business_id = business_id_input
      and s.created_at >= now() - interval '30 days'
    group by si.product_id
    union all
    select oi.product_id, sum(oi.quantity)::numeric
    from public.marketplace_order_items oi
    join public.marketplace_orders o on o.id = oi.order_id
    where oi.business_id = business_id_input
      and o.created_at >= now() - interval '30 days'
      and o.order_status <> 'cancelled'
    group by oi.product_id
  ),
  product_demand as (
    select p.id, p.name, p.quantity, p.low_stock_threshold,
      coalesce(sum(su.units),0)::numeric as units_30d,
      (coalesce(sum(su.units),0) / 30.0)::numeric(12,3) as avg_daily_units
    from public.products p
    left join sold_units su on su.product_id = p.id
    where p.business_id = business_id_input and p.is_active = true
    group by p.id, p.name, p.quantity, p.low_stock_threshold
  ),
  customer_counts as (
    select count(*)::integer total_buyers,
      count(*) filter (where order_count > 1)::integer repeat_buyers,
      count(*) filter (where order_count = 1)::integer one_time_buyers
    from (
      select o.customer_user_id, count(*) order_count
      from public.marketplace_orders o
      where o.business_id = business_id_input
        and o.created_at >= now() - interval '90 days'
        and o.order_status <> 'cancelled'
      group by o.customer_user_id
    ) c
  )
  select jsonb_build_object(
    'sales_forecast', (
      select jsonb_build_object(
        'available', active_days >= 5,
        'next_7_day_revenue',
          case when active_days >= 5
            then round((recent_avg * 0.7 + avg_28 * 0.3) * 7 * trend_factor, 2)
            else 0 end,
        'recent_daily_average', recent_avg,
        'previous_daily_average', previous_avg,
        'weekly_change_pct',
          case when previous_avg > 0
            then round(((recent_avg / previous_avg) - 1) * 100, 1)
            else 0 end,
        'active_sales_days', active_days,
        'confidence',
          case when active_days >= 20 then 'Moderate'
               when active_days >= 10 then 'Low'
               else 'Very limited' end,
        'explanation',
          case when active_days >= 5
            then 'A short-term estimate blending the last 7 days (70%) with the 28-day average (30%), adjusted by the recent weekly trend. It is not a guarantee.'
            else 'At least 5 days with recorded sales in the last 28 days are needed before SmartBiz displays a sales estimate. Keep recording sales and orders.' end
      )
      from sales_forecast
    ),
    'restock_recommendations', (
      select coalesce(jsonb_agg(
        jsonb_build_object(
          'product_name', name,
          'current_stock', quantity,
          'units_sold_30d', units_30d,
          'avg_daily_units', avg_daily_units,
          'days_of_stock',
            case when avg_daily_units > 0 then round(quantity / avg_daily_units,1) else null end,
          'suggested_reorder',
            case when avg_daily_units > 0
              then greatest(0, ceil(avg_daily_units * 14 - quantity))::integer
              else greatest(0, low_stock_threshold - quantity)::integer end
        )
        order by
          case when avg_daily_units > 0 then quantity / avg_daily_units else 999999 end,
          units_30d desc
      ), '[]'::jsonb)
      from product_demand
    ),
    'customer_patterns', (
      select jsonb_build_object(
        'total_buyers', total_buyers,
        'repeat_buyers', repeat_buyers,
        'one_time_buyers', one_time_buyers,
        'repeat_buyer_share_pct',
          case when total_buyers > 0
            then round(repeat_buyers::numeric / total_buyers * 100,1)
            else 0 end,
        'period_days', 90
      )
      from customer_counts
    )
  ) into result;

  return result;
end;
$function$;

revoke all on function public.smartbiz_business_predictive_insights(uuid) from public;
grant execute on function public.smartbiz_business_predictive_insights(uuid) to authenticated;

comment on function public.smartbiz_business_predictive_insights(uuid) is
'Read-only SmartBiz seller estimates: short-term revenue outlook, stock cover/reorder heuristics, and 90-day repeat-buyer patterns. Not a trained ML forecast.';
