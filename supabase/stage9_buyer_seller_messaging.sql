-- SmartBiz Stage 9: Buyer–Seller Messaging
-- Run ONCE in Supabase SQL Editor after Stage 8. Safe to re-run.
-- Messages are private to the customer and members of the relevant seller business.

create table if not exists public.marketplace_conversations (
  id uuid primary key default gen_random_uuid(),
  customer_user_id uuid not null references auth.users(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique(customer_user_id, business_id)
);

create table if not exists public.marketplace_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.marketplace_conversations(id) on delete cascade,
  sender_user_id uuid not null references auth.users(id) on delete cascade,
  message_body text not null check (char_length(trim(message_body)) between 1 and 3000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists marketplace_conversations_customer_idx
  on public.marketplace_conversations(customer_user_id, last_message_at desc);
create index if not exists marketplace_conversations_business_idx
  on public.marketplace_conversations(business_id, last_message_at desc);
create index if not exists marketplace_messages_conversation_idx
  on public.marketplace_messages(conversation_id, created_at asc);

alter table public.marketplace_conversations enable row level security;
alter table public.marketplace_messages enable row level security;

drop policy if exists "Conversation participants can view conversations" on public.marketplace_conversations;
create policy "Conversation participants can view conversations" on public.marketplace_conversations
for select to authenticated
using (customer_user_id = auth.uid() or public.is_business_member(business_id));

drop policy if exists "Conversation participants can view messages" on public.marketplace_messages;
create policy "Conversation participants can view messages" on public.marketplace_messages
for select to authenticated
using (exists (
  select 1 from public.marketplace_conversations c
  where c.id = conversation_id
    and (c.customer_user_id = auth.uid() or public.is_business_member(c.business_id))
));

revoke all on public.marketplace_conversations, public.marketplace_messages from anon, authenticated;
grant select on public.marketplace_conversations, public.marketplace_messages to authenticated;

create or replace function public.start_marketplace_conversation(
  business_id_input uuid,
  product_id_input uuid,
  initial_message_input text
) returns uuid
language plpgsql security definer set search_path = ''
as $function$
declare
  uid uuid := auth.uid();
  conversation_value uuid;
  product_business uuid;
begin
  if uid is null then raise exception 'Please sign in to message a seller.'; end if;
  if not exists (select 1 from public.profiles p where p.id = uid and p.account_type = 'customer') then
    raise exception 'Only customer accounts can start a seller conversation.';
  end if;
  if char_length(trim(coalesce(initial_message_input,''))) < 1 or char_length(initial_message_input) > 3000 then
    raise exception 'Write a message of 1 to 3000 characters.';
  end if;
  if not exists (
    select 1 from public.seller_shops sh
    join public.profiles sp on sp.id = sh.seller_user_id
    where sh.business_id = business_id_input and sh.shop_status = 'ready'
      and sp.account_type = 'seller' and sp.seller_status = 'approved'
  ) then raise exception 'This approved shop is not available for messaging.'; end if;
  if product_id_input is not null then
    select business_id into product_business from public.products
    where id = product_id_input and business_id = business_id_input and is_active = true and is_published = true;
    if product_business is null then raise exception 'This published product is no longer available.'; end if;
  end if;

  insert into public.marketplace_conversations(customer_user_id,business_id,product_id)
  values(uid,business_id_input,product_id_input)
  on conflict(customer_user_id,business_id) do update
    set product_id = coalesce(excluded.product_id, public.marketplace_conversations.product_id)
  returning id into conversation_value;

  insert into public.marketplace_messages(conversation_id,sender_user_id,message_body)
  values(conversation_value,uid,trim(initial_message_input));
  update public.marketplace_conversations set last_message_at = now() where id = conversation_value;
  return conversation_value;
end;
$function$;

create or replace function public.send_marketplace_message(
  conversation_id_input uuid,
  message_body_input text
) returns uuid
language plpgsql security definer set search_path = ''
as $function$
declare
  uid uuid := auth.uid();
  message_value uuid;
  business_value uuid;
  customer_value uuid;
begin
  if uid is null then raise exception 'Please sign in to send a message.'; end if;
  if char_length(trim(coalesce(message_body_input,''))) < 1 or char_length(message_body_input) > 3000 then
    raise exception 'Write a message of 1 to 3000 characters.';
  end if;
  select business_id, customer_user_id into business_value, customer_value
  from public.marketplace_conversations where id = conversation_id_input;
  if business_value is null then raise exception 'Conversation not found.'; end if;
  if uid <> customer_value and not public.is_business_member(business_value) then
    raise exception 'You are not a participant in this conversation.';
  end if;
  insert into public.marketplace_messages(conversation_id,sender_user_id,message_body)
  values(conversation_id_input,uid,trim(message_body_input)) returning id into message_value;
  update public.marketplace_conversations set last_message_at = now() where id = conversation_id_input;
  return message_value;
end;
$function$;

revoke all on function public.start_marketplace_conversation(uuid,uuid,text) from public;
revoke all on function public.send_marketplace_message(uuid,text) from public;
grant execute on function public.start_marketplace_conversation(uuid,uuid,text) to authenticated;
grant execute on function public.send_marketplace_message(uuid,text) to authenticated;

-- Optional Realtime publication: polling in the website remains available if Realtime is not enabled.
do $block$
begin
  alter publication supabase_realtime add table public.marketplace_messages;
exception when duplicate_object then null;
when undefined_object then null;
end;
$block$;
