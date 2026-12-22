-- SmartBiz Stage 9 Upgrade: live unread message and order notification badges.
-- Run ONCE after stage9_buyer_seller_messaging.sql. Safe to re-run.

create table if not exists public.smartbiz_notifications (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 notification_type text not null check(notification_type in ('new_order','order_status')),
 reference_id uuid not null,
 title text not null,
 body text not null,
 created_at timestamptz not null default now(),
 read_at timestamptz
);
create index if not exists smartbiz_notifications_user_unread_idx
 on public.smartbiz_notifications(user_id,created_at desc) where read_at is null;
alter table public.smartbiz_notifications enable row level security;
drop policy if exists "Users read own notifications" on public.smartbiz_notifications;
create policy "Users read own notifications" on public.smartbiz_notifications for select to authenticated using(user_id=auth.uid());
drop policy if exists "Users mark own notifications read" on public.smartbiz_notifications;
create policy "Users mark own notifications read" on public.smartbiz_notifications for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
grant select,update on public.smartbiz_notifications to authenticated;
revoke insert,delete on public.smartbiz_notifications from anon,authenticated;

create or replace function public.smartbiz_notify_new_marketplace_order()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare seller_id uuid;
begin
 for seller_id in
  select distinct x.user_id from (
   select bm.user_id from public.business_members bm where bm.business_id=new.business_id
   union select sh.seller_user_id from public.seller_shops sh where sh.business_id=new.business_id
  ) x where x.user_id is not null and x.user_id<>new.customer_user_id
 loop
  insert into public.smartbiz_notifications(user_id,notification_type,reference_id,title,body)
  values(seller_id,'new_order',new.id,'New customer order','Order '||new.order_number||' has arrived.');
 end loop;
 return new;
end;$fn$;
drop trigger if exists smartbiz_notify_new_marketplace_order on public.marketplace_orders;
create trigger smartbiz_notify_new_marketplace_order after insert on public.marketplace_orders
for each row execute function public.smartbiz_notify_new_marketplace_order();

create or replace function public.smartbiz_notify_order_status_change()
returns trigger language plpgsql security definer set search_path=''
as $fn$
begin
 if new.order_status is distinct from old.order_status then
  insert into public.smartbiz_notifications(user_id,notification_type,reference_id,title,body)
  values(new.customer_user_id,'order_status',new.id,'Seller updated your order','Order '||new.order_number||' is now '||replace(new.order_status,'_',' ')||'.');
 end if;
 return new;
end;$fn$;
drop trigger if exists smartbiz_notify_order_status_change on public.marketplace_orders;
create trigger smartbiz_notify_order_status_change after update of order_status on public.marketplace_orders
for each row execute function public.smartbiz_notify_order_status_change();

create or replace function public.mark_marketplace_conversation_read(conversation_id_input uuid)
returns void language plpgsql security definer set search_path=''
as $fn$
declare uid uuid:=auth.uid(); biz uuid; customer uuid;
begin
 if uid is null then raise exception 'Please sign in.'; end if;
 select business_id,customer_user_id into biz,customer from public.marketplace_conversations where id=conversation_id_input;
 if biz is null then raise exception 'Conversation not found.'; end if;
 if uid<>customer and not public.is_business_member(biz) then raise exception 'You cannot access this conversation.'; end if;
 update public.marketplace_messages set read_at=now()
 where conversation_id=conversation_id_input and sender_user_id<>uid and read_at is null;
end;$fn$;
revoke all on function public.mark_marketplace_conversation_read(uuid) from public;
grant execute on function public.mark_marketplace_conversation_read(uuid) to authenticated;
