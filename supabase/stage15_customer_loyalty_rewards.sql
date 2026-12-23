-- SmartBiz Stage 15: Customer Loyalty & Rewards
-- Run once in Supabase SQL Editor. Safe to re-run.

create table if not exists public.loyalty_settings (
  id boolean primary key default true check (id = true),
  points_per_1000 numeric(8,2) not null default 1 check (points_per_1000 > 0 and points_per_1000 <= 100),
  updated_at timestamptz not null default now()
);
insert into public.loyalty_settings(id,points_per_1000) values(true,1) on conflict(id) do nothing;

create table if not exists public.loyalty_rewards (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  points_cost integer not null check(points_cost > 0),
  reward_value numeric(14,2) not null default 0 check(reward_value >= 0),
  reward_type text not null default 'voucher' check(reward_type in ('voucher','gift','benefit')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
insert into public.loyalty_rewards(title,description,points_cost,reward_value,reward_type)
select 'TZS 5,000 SmartBiz voucher','A reward voucher to present to a participating SmartBiz seller.',100,5000,'voucher'
where not exists(select 1 from public.loyalty_rewards where title='TZS 5,000 SmartBiz voucher');
insert into public.loyalty_rewards(title,description,points_cost,reward_value,reward_type)
select 'TZS 12,000 SmartBiz voucher','A higher-value reward voucher to present to a participating SmartBiz seller.',200,12000,'voucher'
where not exists(select 1 from public.loyalty_rewards where title='TZS 12,000 SmartBiz voucher');

create table if not exists public.loyalty_ledger (
  id uuid primary key default gen_random_uuid(),
  customer_user_id uuid not null references auth.users(id) on delete cascade,
  points_change integer not null check(points_change <> 0),
  entry_type text not null check(entry_type in ('earned','redeemed','adjustment')),
  description text not null,
  source_order_id uuid references public.marketplace_orders(id) on delete set null,
  created_at timestamptz not null default now()
);
create unique index if not exists loyalty_ledger_one_earn_per_order
  on public.loyalty_ledger(source_order_id) where source_order_id is not null and entry_type='earned';
create index if not exists loyalty_ledger_customer_date_idx on public.loyalty_ledger(customer_user_id,created_at desc);

create table if not exists public.loyalty_redemptions (
  id uuid primary key default gen_random_uuid(),
  customer_user_id uuid not null references auth.users(id) on delete cascade,
  reward_id uuid not null references public.loyalty_rewards(id),
  points_spent integer not null check(points_spent > 0),
  reward_code text not null unique,
  status text not null default 'issued' check(status in ('issued','used','expired','cancelled')),
  created_at timestamptz not null default now()
);
create index if not exists loyalty_redemptions_customer_idx on public.loyalty_redemptions(customer_user_id,created_at desc);

create table if not exists public.seller_loyalty_offers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  title text not null check(length(trim(title)) between 3 and 100),
  description text,
  minimum_tier text not null default 'bronze' check(minimum_tier in ('bronze','silver','gold')),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check(ends_at is null or ends_at > starts_at)
);
create index if not exists seller_loyalty_offers_business_idx on public.seller_loyalty_offers(business_id,created_at desc);

alter table public.loyalty_settings enable row level security;
alter table public.loyalty_rewards enable row level security;
alter table public.loyalty_ledger enable row level security;
alter table public.loyalty_redemptions enable row level security;
alter table public.seller_loyalty_offers enable row level security;

drop policy if exists "Loyalty settings readable by signed in users" on public.loyalty_settings;
create policy "Loyalty settings readable by signed in users" on public.loyalty_settings for select to authenticated using(true);
drop policy if exists "Admins manage loyalty settings" on public.loyalty_settings;
create policy "Admins manage loyalty settings" on public.loyalty_settings for all to authenticated using(public.is_smartbiz_admin()) with check(public.is_smartbiz_admin());
drop policy if exists "Active rewards visible to customers" on public.loyalty_rewards;
create policy "Active rewards visible to customers" on public.loyalty_rewards for select to authenticated using(is_active or public.is_smartbiz_admin());
drop policy if exists "Admins manage rewards" on public.loyalty_rewards;
create policy "Admins manage rewards" on public.loyalty_rewards for all to authenticated using(public.is_smartbiz_admin()) with check(public.is_smartbiz_admin());
drop policy if exists "Customers read own loyalty ledger" on public.loyalty_ledger;
create policy "Customers read own loyalty ledger" on public.loyalty_ledger for select to authenticated using(customer_user_id=auth.uid() or public.is_smartbiz_admin());
drop policy if exists "Customers read own redemptions" on public.loyalty_redemptions;
create policy "Customers read own redemptions" on public.loyalty_redemptions for select to authenticated using(customer_user_id=auth.uid() or public.is_smartbiz_admin());
drop policy if exists "Sellers manage own loyalty offers" on public.seller_loyalty_offers;
create policy "Sellers manage own loyalty offers" on public.seller_loyalty_offers for all to authenticated using(public.is_business_member(business_id) or public.is_smartbiz_admin()) with check(public.is_business_member(business_id) or public.is_smartbiz_admin());
drop policy if exists "Customers view current seller loyalty offers" on public.seller_loyalty_offers;
create policy "Customers view current seller loyalty offers" on public.seller_loyalty_offers for select to authenticated using(is_active and starts_at<=now() and (ends_at is null or ends_at>now()));

grant select on public.loyalty_settings,public.loyalty_rewards,public.loyalty_ledger,public.loyalty_redemptions,public.seller_loyalty_offers to authenticated;
grant insert,update,delete on public.loyalty_settings,public.loyalty_rewards,public.seller_loyalty_offers to authenticated;
revoke insert,update,delete on public.loyalty_ledger,public.loyalty_redemptions from anon,authenticated;

create or replace function public.smartbiz_award_loyalty_points()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare rate_value numeric(8,2); points_value integer;
begin
  if new.order_status='completed' and old.order_status is distinct from 'completed' then
    select points_per_1000 into rate_value from public.loyalty_settings where id=true;
    points_value := floor((new.subtotal/1000.0)*coalesce(rate_value,1))::integer;
    if points_value>0 then
      insert into public.loyalty_ledger(customer_user_id,points_change,entry_type,description,source_order_id)
      values(new.customer_user_id,points_value,'earned','Points earned from completed order '||new.order_number,new.id)
      on conflict do nothing;
    end if;
  end if;
  return new;
end;
$function$;
drop trigger if exists smartbiz_order_loyalty_award on public.marketplace_orders;
create trigger smartbiz_order_loyalty_award after update of order_status on public.marketplace_orders
for each row execute function public.smartbiz_award_loyalty_points();

create or replace function public.smartbiz_redeem_loyalty_reward(reward_id_input uuid)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare uid uuid:=auth.uid(); reward_row record; balance_value integer; code_value text;
begin
  if uid is null then raise exception 'Please sign in to redeem rewards.'; end if;
  if not exists(select 1 from public.profiles where id=uid and account_type='customer') then raise exception 'Only customer accounts can redeem rewards.'; end if;
  select id,title,points_cost,reward_value,reward_type into reward_row from public.loyalty_rewards where id=reward_id_input and is_active=true;
  if not found then raise exception 'This reward is no longer available.'; end if;
  select coalesce(sum(points_change),0)::integer into balance_value from public.loyalty_ledger where customer_user_id=uid;
  if balance_value<reward_row.points_cost then raise exception 'You do not have enough points for this reward.'; end if;
  code_value:='SBREW-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  insert into public.loyalty_redemptions(customer_user_id,reward_id,points_spent,reward_code)
  values(uid,reward_row.id,reward_row.points_cost,code_value);
  insert into public.loyalty_ledger(customer_user_id,points_change,entry_type,description)
  values(uid,-reward_row.points_cost,'redeemed','Redeemed: '||reward_row.title);
  return jsonb_build_object('reward_code',code_value,'reward_title',reward_row.title,'points_spent',reward_row.points_cost,'reward_value',reward_row.reward_value,'reward_type',reward_row.reward_type);
end;
$function$;
revoke all on function public.smartbiz_redeem_loyalty_reward(uuid) from public;
grant execute on function public.smartbiz_redeem_loyalty_reward(uuid) to authenticated;

-- Customer summary aggregates the complete ledger, not just the recent history page.
create or replace function public.smartbiz_customer_loyalty_summary()
returns jsonb language plpgsql stable security definer set search_path=''
as $function$
declare uid uuid:=auth.uid();
begin
 if uid is null then raise exception 'Please sign in to view loyalty points.'; end if;
 return jsonb_build_object(
  'points_balance',coalesce((select sum(points_change) from public.loyalty_ledger where customer_user_id=uid),0),
  'lifetime_earned',coalesce((select sum(points_change) from public.loyalty_ledger where customer_user_id=uid and points_change>0),0),
  'lifetime_redeemed',coalesce((select sum(-points_change) from public.loyalty_ledger where customer_user_id=uid and points_change<0),0)
 );
end;
$function$;
revoke all on function public.smartbiz_customer_loyalty_summary() from public;
grant execute on function public.smartbiz_customer_loyalty_summary() to authenticated;

-- Admin-only reporting function: platform-wide loyalty totals.
create or replace function public.smartbiz_loyalty_admin_summary()
returns jsonb language plpgsql stable security definer set search_path=''
as $function$
begin
 if not public.is_smartbiz_admin() then raise exception 'Administrator access required.'; end if;
 return jsonb_build_object(
  'points_issued',coalesce((select sum(points_change) from public.loyalty_ledger where points_change>0),0),
  'points_redeemed',coalesce((select sum(-points_change) from public.loyalty_ledger where points_change<0),0),
  'participating_customers',(select count(distinct customer_user_id) from public.loyalty_ledger),
  'active_rewards',(select count(*) from public.loyalty_rewards where is_active=true)
 );
end;
$function$;
revoke all on function public.smartbiz_loyalty_admin_summary() from public;
grant execute on function public.smartbiz_loyalty_admin_summary() to authenticated;
