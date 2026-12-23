-- SmartBiz Stage 19: Security, Performance & Quality Assurance
-- Run once in Supabase SQL Editor. Safe to re-run.
-- This migration adds targeted indexes and an admin-only, read-only RLS audit.
-- It does NOT weaken or replace existing RLS policies.

-- Targeted indexes for frequent marketplace and admin lookups.
create index if not exists smartbiz_products_business_listing_idx
  on public.products (business_id, is_active, is_published);
create index if not exists smartbiz_orders_business_created_idx
  on public.marketplace_orders (business_id, created_at desc);
create index if not exists smartbiz_orders_customer_created_idx
  on public.marketplace_orders (customer_user_id, created_at desc);
create index if not exists smartbiz_order_items_order_idx
  on public.marketplace_order_items (order_id);
create index if not exists smartbiz_profiles_type_created_idx
  on public.profiles (account_type, created_at desc);
create index if not exists smartbiz_admin_activity_created_idx
  on public.admin_activity_log (created_at desc);
create index if not exists smartbiz_reports_status_created_idx
  on public.marketplace_reports (status, created_at desc);

-- Read-only security audit. Only SmartBiz admins may execute it.
create or replace function public.smartbiz_stage19_security_audit()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare result jsonb;
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then
    raise exception 'Only SmartBiz administrators can run the platform security audit.';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'table_name', t.table_name,
      'exists', c.oid is not null,
      'rls_enabled', coalesce(c.relrowsecurity, false),
      'policy_count', coalesce(p.policy_count, 0),
      'policies', coalesce(p.policy_names, '[]'::jsonb)
    ) order by t.table_name
  ), '[]'::jsonb)
  into result
  from unnest(array[
    'profiles',
    'products',
    'seller_shops',
    'marketplace_orders',
    'marketplace_order_items',
    'marketplace_reports',
    'admin_activity_log',
    'stock_movements'
  ]) as t(table_name)
  left join pg_catalog.pg_class c
    on c.relname = t.table_name
   and c.relnamespace = 'public'::regnamespace
   and c.relkind in ('r','p')
  left join lateral (
    select count(*)::integer as policy_count,
      coalesce(jsonb_agg(pol.polname order by pol.polname), '[]'::jsonb) as policy_names
    from pg_catalog.pg_policy pol
    where pol.polrelid = c.oid
  ) p on true;

  return result;
end;
$function$;

revoke all on function public.smartbiz_stage19_security_audit() from public;
grant execute on function public.smartbiz_stage19_security_audit() to authenticated;

select 'SmartBiz Stage 19 security, performance and QA migration completed.' as status;
