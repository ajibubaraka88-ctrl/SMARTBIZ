-- SmartBiz Stage 16: Advanced Search & Recommendations
-- Run once in Supabase SQL Editor after Stage 15.
-- Stores only signed-in users' product views and search terms for discovery features.

create table if not exists public.smartbiz_discovery_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  event_type text not null check (event_type in ('view','search')),
  product_id uuid references public.products(id) on delete cascade,
  search_term text,
  created_at timestamptz not null default now(),
  constraint smartbiz_discovery_event_payload_check check (
    (event_type='view' and product_id is not null and search_term is null)
    or (event_type='search' and product_id is null and search_term is not null and length(trim(search_term)) between 2 and 120)
  )
);

create index if not exists smartbiz_discovery_events_user_date_idx
  on public.smartbiz_discovery_events(user_id, created_at desc);
create index if not exists smartbiz_discovery_events_product_date_idx
  on public.smartbiz_discovery_events(product_id, created_at desc)
  where event_type='view' and product_id is not null;
create index if not exists smartbiz_discovery_events_type_date_idx
  on public.smartbiz_discovery_events(event_type, created_at desc);

alter table public.smartbiz_discovery_events enable row level security;

drop policy if exists "Users record their own discovery activity" on public.smartbiz_discovery_events;
create policy "Users record their own discovery activity"
  on public.smartbiz_discovery_events for insert to authenticated
  with check (user_id=auth.uid());

drop policy if exists "Users read their own discovery activity" on public.smartbiz_discovery_events;
create policy "Users read their own discovery activity"
  on public.smartbiz_discovery_events for select to authenticated
  using (user_id=auth.uid() or public.is_smartbiz_admin());

grant select,insert on public.smartbiz_discovery_events to authenticated;
revoke update,delete on public.smartbiz_discovery_events from anon,authenticated;
revoke all on public.smartbiz_discovery_events from anon;

-- Retention helper: admins may run this manually to remove old discovery events.
-- Keep 180 days of activity; no automatic scheduled job is required.
create or replace function public.smartbiz_prune_discovery_events()
returns integer language plpgsql security definer set search_path=''
as $$
declare removed_count integer;
begin
  if not public.is_smartbiz_admin() then raise exception 'Administrator access required.'; end if;
  delete from public.smartbiz_discovery_events where created_at < now()-interval '180 days';
  get diagnostics removed_count = row_count;
  return removed_count;
end;
$$;
revoke all on function public.smartbiz_prune_discovery_events() from public;
grant execute on function public.smartbiz_prune_discovery_events() to authenticated;


-- Public-safe aggregate: returns only product IDs and view totals, never user identities.
create or replace function public.smartbiz_marketplace_trending_products()
returns table(product_id uuid, view_count bigint)
language sql stable security definer set search_path=''
as $$
  select e.product_id, count(*)::bigint as view_count
  from public.smartbiz_discovery_events e
  join public.products p on p.id=e.product_id
  join public.seller_shops s on s.business_id=p.business_id
  where e.event_type='view'
    and e.created_at >= now()-interval '30 days'
    and p.is_active=true and p.is_published=true
    and public.is_approved_smartbiz_seller(s.seller_user_id)
  group by e.product_id
  order by count(*) desc
  limit 20;
$$;
revoke all on function public.smartbiz_marketplace_trending_products() from public;
grant execute on function public.smartbiz_marketplace_trending_products() to anon,authenticated;
