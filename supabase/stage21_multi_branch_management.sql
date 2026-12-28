-- Blessyl Smart Market | Phase 2, Stage 21: Multi-Branch Management
-- Adds branch records, branch-level inventory and auditable stock transfers.
-- Existing business-wide products and stock remain unchanged; branch stock is
-- introduced separately and is NOT automatically copied from central stock.

create table if not exists public.business_branches (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  branch_name text not null check (length(trim(branch_name)) between 2 and 120),
  branch_code text,
  address text,
  city text,
  phone text,
  email text,
  is_primary boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, branch_code)
);
create index if not exists business_branches_business_idx on public.business_branches(business_id);

create table if not exists public.branch_inventory (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.business_branches(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  quantity numeric(14,2) not null default 0 check (quantity >= 0),
  updated_at timestamptz not null default now(),
  unique(branch_id, product_id)
);
create index if not exists branch_inventory_branch_idx on public.branch_inventory(branch_id);

create table if not exists public.branch_stock_transfers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  from_branch_id uuid not null references public.business_branches(id) on delete restrict,
  to_branch_id uuid not null references public.business_branches(id) on delete restrict,
  quantity numeric(14,2) not null check (quantity > 0),
  status text not null default 'requested' check (status in ('requested','approved','dispatched','received','rejected','cancelled')),
  notes text,
  requested_by uuid not null default auth.uid() references auth.users(id),
  approved_by uuid references auth.users(id),
  dispatched_by uuid references auth.users(id),
  received_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (from_branch_id <> to_branch_id)
);
create index if not exists branch_transfers_business_idx on public.branch_stock_transfers(business_id, created_at desc);

alter table public.business_branches enable row level security;
alter table public.branch_inventory enable row level security;
alter table public.branch_stock_transfers enable row level security;

drop policy if exists "Business members manage branches" on public.business_branches;
create policy "Business members manage branches" on public.business_branches
for all to authenticated using (exists (select 1 from public.business_members bm where bm.business_id=business_branches.business_id and bm.user_id=auth.uid()))
with check (exists (select 1 from public.business_members bm where bm.business_id=business_branches.business_id and bm.user_id=auth.uid()));

drop policy if exists "Business members manage branch inventory" on public.branch_inventory;
create policy "Business members manage branch inventory" on public.branch_inventory
for all to authenticated using (exists (select 1 from public.business_branches b join public.business_members bm on bm.business_id=b.business_id where b.id=branch_inventory.branch_id and bm.user_id=auth.uid()))
with check (exists (select 1 from public.business_branches b join public.business_members bm on bm.business_id=b.business_id where b.id=branch_inventory.branch_id and bm.user_id=auth.uid()) and exists (select 1 from public.products p join public.business_branches b on b.business_id=p.business_id where p.id=branch_inventory.product_id and b.id=branch_inventory.branch_id));

drop policy if exists "Business members manage branch transfers" on public.branch_stock_transfers;
create policy "Business members manage branch transfers" on public.branch_stock_transfers
for all to authenticated using (exists (select 1 from public.business_members bm where bm.business_id=branch_stock_transfers.business_id and bm.user_id=auth.uid()))
with check (exists (select 1 from public.business_members bm where bm.business_id=branch_stock_transfers.business_id and bm.user_id=auth.uid()) and exists (select 1 from public.business_branches b where b.id=branch_stock_transfers.from_branch_id and b.business_id=branch_stock_transfers.business_id) and exists (select 1 from public.business_branches b where b.id=branch_stock_transfers.to_branch_id and b.business_id=branch_stock_transfers.business_id) and exists (select 1 from public.products p where p.id=branch_stock_transfers.product_id and p.business_id=branch_stock_transfers.business_id));

select 'Blessyl Stage 21 tables and row-level security policies created.' as status;
