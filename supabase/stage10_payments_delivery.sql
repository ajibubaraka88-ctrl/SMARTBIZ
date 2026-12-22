-- SmartBiz Stage 10: manual payment recording, seller/admin confirmation and delivery tracking.
-- Run after the existing Stage 8 and Stage 9 migrations. Safe to re-run.

alter table public.marketplace_orders
  add column if not exists payment_provider text,
  add column if not exists payment_reference text,
  add column if not exists payer_phone text,
  add column if not exists payment_submitted_at timestamptz,
  add column if not exists payment_verified_at timestamptz,
  add column if not exists payment_verified_by uuid references auth.users(id),
  add column if not exists payment_note text,
  add column if not exists delivery_fee numeric(14,2) not null default 0,
  add column if not exists delivery_status text not null default 'pending',
  add column if not exists delivery_tracking text,
  add column if not exists delivery_note text,
  add column if not exists dispatched_at timestamptz,
  add column if not exists delivered_at timestamptz;

alter table public.marketplace_orders drop constraint if exists marketplace_orders_delivery_status_check;
alter table public.marketplace_orders add constraint marketplace_orders_delivery_status_check
  check (delivery_status in ('pending','preparing','dispatched','delivered','failed','collection_ready'));
alter table public.marketplace_orders drop constraint if exists marketplace_orders_delivery_fee_check;
alter table public.marketplace_orders add constraint marketplace_orders_delivery_fee_check check (delivery_fee >= 0);

create index if not exists marketplace_orders_payment_status_idx on public.marketplace_orders(payment_status, created_at desc);
create index if not exists marketplace_orders_delivery_status_idx on public.marketplace_orders(delivery_status, created_at desc);

-- Customer records a mobile-money or bank transfer reference. This does not move money.
create or replace function public.submit_marketplace_payment(
  order_id_input uuid, provider_input text, reference_input text, payer_phone_input text default null
) returns void language plpgsql security definer set search_path = '' as $function$
declare o public.marketplace_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  select * into o from public.marketplace_orders where id=order_id_input for update;
  if not found then raise exception 'Order not found.'; end if;
  if o.customer_user_id <> auth.uid() then raise exception 'You can only submit payment for your own order.'; end if;
  if o.payment_method not in ('mobile_money','bank_transfer') then raise exception 'This order does not require a payment reference.'; end if;
  if o.payment_status = 'paid' then raise exception 'This payment is already confirmed.'; end if;
  if length(trim(coalesce(provider_input,''))) < 2 then raise exception 'Choose the payment provider.'; end if;
  if length(trim(coalesce(reference_input,''))) < 3 then raise exception 'Enter the transaction/reference number.'; end if;
  update public.marketplace_orders set payment_provider=trim(provider_input), payment_reference=trim(reference_input),
    payer_phone=nullif(trim(coalesce(payer_phone_input,'')),''), payment_status='pending',
    payment_submitted_at=now(), payment_verified_at=null, payment_verified_by=null,
    payment_note='Payment reference submitted by customer; awaiting manual verification.', updated_at=now()
  where id=order_id_input;
end; $function$;
revoke all on function public.submit_marketplace_payment(uuid,text,text,text) from public;
grant execute on function public.submit_marketplace_payment(uuid,text,text,text) to authenticated;

-- Only the relevant seller/business member or a SmartBiz admin can confirm/reject a payment.
create or replace function public.verify_marketplace_payment(order_id_input uuid, decision_input text, note_input text default null)
returns void language plpgsql security definer set search_path = '' as $function$
declare o public.marketplace_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  if decision_input not in ('paid','failed') then raise exception 'Choose a valid payment decision.'; end if;
  select * into o from public.marketplace_orders where id=order_id_input for update;
  if not found then raise exception 'Order not found.'; end if;
  if not (public.is_business_member(o.business_id) or public.is_smartbiz_admin()) then raise exception 'You cannot verify this payment.'; end if;
  if o.payment_method <> 'cash_on_delivery' and o.payment_submitted_at is null then raise exception 'The customer has not submitted a payment reference yet.'; end if;
  update public.marketplace_orders set payment_status=decision_input, payment_verified_at=now(),
    payment_verified_by=auth.uid(), payment_note=nullif(trim(coalesce(note_input,'')),''), updated_at=now()
  where id=order_id_input;
end; $function$;
revoke all on function public.verify_marketplace_payment(uuid,text,text) from public;
grant execute on function public.verify_marketplace_payment(uuid,text,text) to authenticated;

-- Seller/admin sets delivery fee and progress. Customer can read updates through existing order SELECT policy.
create or replace function public.update_marketplace_delivery(
  order_id_input uuid, fee_input numeric, status_input text, tracking_input text default null, note_input text default null
) returns void language plpgsql security definer set search_path = '' as $function$
declare o public.marketplace_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  if fee_input is null or fee_input < 0 or fee_input > 100000000 then raise exception 'Enter a valid delivery fee.'; end if;
  if status_input not in ('pending','preparing','dispatched','delivered','failed','collection_ready') then raise exception 'Invalid delivery status.'; end if;
  select * into o from public.marketplace_orders where id=order_id_input for update;
  if not found then raise exception 'Order not found.'; end if;
  if not (public.is_business_member(o.business_id) or public.is_smartbiz_admin()) then raise exception 'You cannot update this delivery.'; end if;
  update public.marketplace_orders set delivery_fee=fee_input, delivery_status=status_input,
    delivery_tracking=nullif(trim(coalesce(tracking_input,'')),''), delivery_note=nullif(trim(coalesce(note_input,'')),''),
    dispatched_at=case when status_input='dispatched' and dispatched_at is null then now() else dispatched_at end,
    delivered_at=case when status_input='delivered' and delivered_at is null then now() else delivered_at end,
    updated_at=now() where id=order_id_input;
end; $function$;
revoke all on function public.update_marketplace_delivery(uuid,numeric,text,text,text) from public;
grant execute on function public.update_marketplace_delivery(uuid,numeric,text,text,text) to authenticated;

comment on column public.marketplace_orders.payment_reference is 'Customer-submitted reference for manual verification; not a gateway transaction.';
comment on column public.marketplace_orders.delivery_fee is 'Seller-entered delivery fee in the order currency.';
