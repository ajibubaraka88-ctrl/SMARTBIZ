-- SmartBiz Stage 5: user accounts, roles and seller approval workflow.
-- Run AFTER Foundation, Stage 3 and Stage 4 migrations.
-- This migration preserves existing businesses, products, inventory and sales.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  account_type text not null default 'customer'
    check (account_type in ('customer','seller','admin')),
  seller_status text not null default 'not_applied'
    check (seller_status in ('not_applied','pending','approved','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.seller_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  business_name text not null,
  business_type text not null,
  phone text not null,
  location text not null,
  description text,
  status text not null default 'pending'
    check (status in ('pending','approved','rejected')),
  admin_notes text,
  reviewed_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create index if not exists seller_applications_status_created_idx
  on public.seller_applications(status, created_at desc);

alter table public.profiles enable row level security;
alter table public.seller_applications enable row level security;

-- Admin check is centralised and cannot be self-assigned through public registration.
create or replace function public.is_smartbiz_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.account_type = 'admin'
  );
$$;

revoke all on function public.is_smartbiz_admin() from public;
grant execute on function public.is_smartbiz_admin() to authenticated;

-- New registrations may choose customer or seller only. Admin is never accepted from metadata.
create or replace function public.handle_new_smartbiz_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_type text;
begin
  requested_type := coalesce(new.raw_user_meta_data->>'account_type','customer');
  if requested_type not in ('customer','seller') then
    requested_type := 'customer';
  end if;

  insert into public.profiles(id,email,full_name,account_type)
  values (
    new.id,
    lower(new.email),
    nullif(trim(coalesce(new.raw_user_meta_data->>'full_name','')),''),
    requested_type
  )
  on conflict (id) do update
    set email = excluded.email,
        full_name = coalesce(public.profiles.full_name, excluded.full_name),
        updated_at = now();

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_smartbiz on auth.users;
create trigger on_auth_user_created_smartbiz
after insert on auth.users
for each row execute procedure public.handle_new_smartbiz_user();

-- Backfill existing accounts. Existing users who already own business workspaces
-- remain sellers with approved status; all other existing accounts become customers.
insert into public.profiles(id,email,full_name,account_type,seller_status)
select
  u.id,
  lower(u.email),
  nullif(trim(coalesce(u.raw_user_meta_data->>'full_name','')),''),
  case when exists (
    select 1 from public.business_members bm where bm.user_id = u.id
  ) then 'seller' else 'customer' end,
  case when exists (
    select 1 from public.business_members bm where bm.user_id = u.id
  ) then 'approved' else 'not_applied' end
from auth.users u
on conflict (id) do update
set email = excluded.email,
    account_type = case
      when exists (select 1 from public.business_members bm where bm.user_id = excluded.id)
      then 'seller' else public.profiles.account_type end,
    seller_status = case
      when exists (select 1 from public.business_members bm where bm.user_id = excluded.id)
      then 'approved' else public.profiles.seller_status end,
    updated_at = now();

-- Existing profile visibility: users see their own profile; admins can review applicants.
drop policy if exists "Users can view own SmartBiz profile" on public.profiles;
create policy "Users can view own SmartBiz profile" on public.profiles
for select to authenticated
using (id = auth.uid() or public.is_smartbiz_admin());

drop policy if exists "Users can update own SmartBiz name" on public.profiles;
create policy "Users can update own SmartBiz name" on public.profiles
for update to authenticated
using (id = auth.uid())
with check (id = auth.uid());

grant select on public.profiles to authenticated;
grant update (full_name, updated_at) on public.profiles to authenticated;
revoke insert, delete on public.profiles from anon, authenticated;

-- Seller application access.
drop policy if exists "Applicants and admins can view applications" on public.seller_applications;
create policy "Applicants and admins can view applications" on public.seller_applications
for select to authenticated
using (user_id = auth.uid() or public.is_smartbiz_admin());

-- Seller eligibility helper used by the insert policy below.
create or replace function public.is_smartbiz_seller_applicant()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.account_type = 'seller'
      and p.seller_status in ('not_applied','rejected')
  );
$$;

revoke all on function public.is_smartbiz_seller_applicant() from public;
grant execute on function public.is_smartbiz_seller_applicant() to authenticated;

create or replace function public.mark_seller_application_pending()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles
  set seller_status = 'pending', updated_at = now()
  where id = new.user_id and account_type = 'seller';
  return new;
end;
$$;

drop trigger if exists on_seller_application_created on public.seller_applications;
create trigger on_seller_application_created
after insert on public.seller_applications
for each row execute procedure public.mark_seller_application_pending();

-- Create the insert policy only after its helper function exists.
drop policy if exists "Eligible sellers can submit applications" on public.seller_applications;
create policy "Eligible sellers can submit applications" on public.seller_applications
for insert to authenticated
with check (
  user_id = auth.uid()
  and status = 'pending'
  and public.is_smartbiz_seller_applicant()
);

grant select, insert on public.seller_applications to authenticated;
revoke update, delete on public.seller_applications from anon, authenticated;

-- Only an administrator can approve or reject an application.
create or replace function public.review_seller_application(
  application_id_input uuid,
  decision_input text,
  admin_notes_input text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  application_row record;
begin
  if not public.is_smartbiz_admin() then
    raise exception 'Only SmartBiz administrators can review seller applications.';
  end if;
  if decision_input not in ('approved','rejected') then
    raise exception 'Decision must be approved or rejected.';
  end if;

  select id,user_id,status into application_row
  from public.seller_applications
  where id = application_id_input
  for update;

  if not found then raise exception 'Seller application not found.'; end if;
  if application_row.status <> 'pending' then
    raise exception 'This application has already been reviewed.';
  end if;

  update public.seller_applications
  set status = decision_input,
      admin_notes = nullif(trim(coalesce(admin_notes_input,'')),''),
      reviewed_by = auth.uid(),
      reviewed_at = now()
  where id = application_id_input;

  update public.profiles
  set seller_status = decision_input,
      updated_at = now()
  where id = application_row.user_id;
end;
$$;

revoke all on function public.review_seller_application(uuid,text,text) from public;
grant execute on function public.review_seller_application(uuid,text,text) to authenticated;

-- ADMIN SETUP (manual, one time):
-- After you have created/logged into the account that should administer SmartBiz,
-- replace the placeholder email below with that account's email and run this UPDATE
-- as a separate SQL query. Never grant admin through the public sign-up form.
-- update public.profiles
-- set account_type = 'admin', updated_at = now()
-- where email = lower('REPLACE_WITH_YOUR_SMARTBIZ_ADMIN_EMAIL');
