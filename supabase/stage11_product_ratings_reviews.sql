-- SmartBiz Stage 11: verified-buyer product ratings and reviews.
-- Run after Stage 10. Safe to re-run.

create table if not exists public.product_reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  order_item_id uuid not null unique references public.marketplace_order_items(id) on delete cascade,
  customer_user_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  review_title text,
  review_text text not null check (length(trim(review_text)) between 5 and 2000),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  seller_reply text,
  seller_replied_at timestamptz,
  moderated_by uuid references auth.users(id),
  moderated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists product_reviews_product_status_idx on public.product_reviews(product_id,status,created_at desc);
create index if not exists product_reviews_business_idx on public.product_reviews(business_id,created_at desc);
create index if not exists product_reviews_customer_idx on public.product_reviews(customer_user_id,created_at desc);

alter table public.product_reviews enable row level security;
drop policy if exists "Public can read approved product reviews" on public.product_reviews;
create policy "Public can read approved product reviews" on public.product_reviews
for select to anon, authenticated using (status='approved');
drop policy if exists "Customers sellers and admins can read related reviews" on public.product_reviews;
create policy "Customers sellers and admins can read related reviews" on public.product_reviews
for select to authenticated using (customer_user_id=auth.uid() or public.is_business_member(business_id) or public.is_smartbiz_admin());
revoke insert,update,delete on public.product_reviews from anon,authenticated;
grant select on public.product_reviews to anon,authenticated;

-- Only the customer who owns an order item can review it, and only after delivery/completion.
create or replace function public.submit_product_review(
  order_item_id_input uuid, rating_input integer, title_input text, review_input text
) returns uuid language plpgsql security definer set search_path = '' as $function$
declare oi public.marketplace_order_items%rowtype; ord public.marketplace_orders%rowtype; review_id uuid;
begin
  if auth.uid() is null then raise exception 'Please sign in as a customer.'; end if;
  if rating_input is null or rating_input < 1 or rating_input > 5 then raise exception 'Choose a rating from 1 to 5 stars.'; end if;
  if length(trim(coalesce(review_input,''))) < 5 or length(trim(coalesce(review_input,''))) > 2000 then raise exception 'Write a review between 5 and 2000 characters.'; end if;
  select * into oi from public.marketplace_order_items where id=order_item_id_input;
  if not found then raise exception 'Order item not found.'; end if;
  select * into ord from public.marketplace_orders where id=oi.order_id;
  if not found or ord.customer_user_id <> auth.uid() then raise exception 'You can only review products from your own orders.'; end if;
  if ord.order_status <> 'completed' and ord.delivery_status <> 'delivered' then raise exception 'You can review this product after the order is marked delivered.'; end if;
  if exists(select 1 from public.product_reviews where order_item_id=oi.id) then raise exception 'You have already reviewed this item.'; end if;
  insert into public.product_reviews(product_id,business_id,order_item_id,customer_user_id,rating,review_title,review_text)
  values(oi.product_id,oi.business_id,oi.id,auth.uid(),rating_input,nullif(trim(coalesce(title_input,'')),''),trim(review_input))
  returning id into review_id;
  return review_id;
end; $function$;
revoke all on function public.submit_product_review(uuid,integer,text,text) from public;
grant execute on function public.submit_product_review(uuid,integer,text,text) to authenticated;

-- Admin moderation. Only admins can approve or reject a review.
create or replace function public.moderate_product_review(review_id_input uuid, decision_input text)
returns void language plpgsql security definer set search_path = '' as $function$
begin
  if auth.uid() is null or not public.is_smartbiz_admin() then raise exception 'Only SmartBiz admins can moderate reviews.'; end if;
  if decision_input not in ('approved','rejected') then raise exception 'Choose approve or reject.'; end if;
  update public.product_reviews set status=decision_input,moderated_by=auth.uid(),moderated_at=now(),updated_at=now()
  where id=review_id_input;
  if not found then raise exception 'Review not found.'; end if;
end; $function$;
revoke all on function public.moderate_product_review(uuid,text) from public;
grant execute on function public.moderate_product_review(uuid,text) to authenticated;

-- Sellers may reply only to reviews for products belonging to their business.
create or replace function public.reply_to_product_review(review_id_input uuid, reply_input text)
returns void language plpgsql security definer set search_path = '' as $function$
declare bid uuid;
begin
  if auth.uid() is null then raise exception 'Please sign in.'; end if;
  if length(trim(coalesce(reply_input,''))) < 2 or length(trim(reply_input)) > 1000 then raise exception 'Enter a reply between 2 and 1000 characters.'; end if;
  select business_id into bid from public.product_reviews where id=review_id_input and status='approved';
  if bid is null then raise exception 'Approved review not found.'; end if;
  if not public.is_business_member(bid) and not public.is_smartbiz_admin() then raise exception 'You cannot reply to this review.'; end if;
  update public.product_reviews set seller_reply=trim(reply_input),seller_replied_at=now(),updated_at=now() where id=review_id_input;
end; $function$;
revoke all on function public.reply_to_product_review(uuid,text) from public;
grant execute on function public.reply_to_product_review(uuid,text) to authenticated;
