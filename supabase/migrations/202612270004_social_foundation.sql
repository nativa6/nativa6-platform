-- Additive Nativa6 social foundation. Existing beta tables remain untouched.
create table if not exists public.profile_photos (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 photo_url text not null, caption text not null default '', sort_order integer not null default 0, created_at timestamptz not null default now()
);
create index if not exists profile_photos_user_created_idx on public.profile_photos(user_id,sort_order,created_at desc);
create table if not exists public.friend_requests (
 id uuid primary key default gen_random_uuid(), sender_id uuid not null references public.profiles(id) on delete cascade,
 receiver_id uuid not null references public.profiles(id) on delete cascade,
 status text not null default 'pending' check(status in('pending','accepted','declined','cancelled')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check(sender_id<>receiver_id)
);
create unique index if not exists friend_requests_pending_pair_idx on public.friend_requests(least(sender_id,receiver_id),greatest(sender_id,receiver_id)) where status='pending';
create index if not exists friend_requests_receiver_status_idx on public.friend_requests(receiver_id,status,created_at desc);
create table if not exists public.friendships (
 user_id uuid not null references public.profiles(id) on delete cascade, friend_id uuid not null references public.profiles(id) on delete cascade,
 created_at timestamptz not null default now(), primary key(user_id,friend_id), check(user_id<>friend_id)
);
create index if not exists friendships_friend_idx on public.friendships(friend_id,user_id);
create table if not exists public.conversations (
 id uuid primary key default gen_random_uuid(), created_by uuid not null references public.profiles(id) on delete cascade,
 is_group boolean not null default false, title text, created_at timestamptz not null default now(), last_message_at timestamptz not null default now()
);
create table if not exists public.conversation_members (
 conversation_id uuid not null references public.conversations(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade,
 joined_at timestamptz not null default now(), last_read_at timestamptz, is_muted boolean not null default false, primary key(conversation_id,user_id)
);
create index if not exists conversation_members_user_idx on public.conversation_members(user_id,joined_at desc);
create table if not exists public.conversation_messages (
 id uuid primary key default gen_random_uuid(), conversation_id uuid not null references public.conversations(id) on delete cascade,
 sender_id uuid not null references public.profiles(id) on delete cascade, content text not null check(length(trim(content)) between 1 and 5000),
 message_type text not null default 'text' check(message_type in('text','image','system')), media_url text,
 created_at timestamptz not null default now(), edited_at timestamptz, deleted_at timestamptz
);
create index if not exists conversation_messages_history_idx on public.conversation_messages(conversation_id,created_at desc);
create table if not exists public.post_comments (
 id uuid primary key default gen_random_uuid(), post_id uuid not null references public.posts(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade, content text not null check(length(trim(content)) between 1 and 2000), created_at timestamptz not null default now()
);
create index if not exists post_comments_post_idx on public.post_comments(post_id,created_at);
create table if not exists public.gift_catalog (
 id uuid primary key default gen_random_uuid(), name text not null, asset_url text, coin_price bigint not null check(coin_price>0),
 diamond_reward bigint not null default 0 check(diamond_reward>=0), animation_key text, is_active boolean not null default true, created_at timestamptz not null default now()
);
create table if not exists public.gift_transfers (
 id uuid primary key default gen_random_uuid(), sender_id uuid not null references public.profiles(id), receiver_id uuid not null references public.profiles(id),
 gift_id uuid not null references public.gift_catalog(id), quantity integer not null default 1 check(quantity between 1 and 100),
 total_coins bigint not null check(total_coins>0), created_at timestamptz not null default now(), check(sender_id<>receiver_id)
);
create index if not exists gift_transfers_receiver_idx on public.gift_transfers(receiver_id,created_at desc);
create table if not exists public.user_inventory (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 gift_id uuid not null references public.gift_catalog(id), quantity bigint not null default 0 check(quantity>=0),
 updated_at timestamptz not null default now(), unique(user_id,gift_id)
);
alter table public.wallets add column if not exists diamonds bigint not null default 0 check(diamonds>=0);
alter table public.wallet_transactions add column if not exists currency text not null default 'coins' check(currency in('coins','diamonds'));
alter table public.wallet_transactions add column if not exists status text not null default 'completed' check(status in('pending','completed','failed','refunded'));
alter table public.wallet_transactions add column if not exists idempotency_key text;
create unique index if not exists wallet_transactions_idempotency_idx on public.wallet_transactions(user_id,idempotency_key) where idempotency_key is not null;
create table if not exists public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 actor_id uuid references public.profiles(id) on delete set null, kind text not null check(kind in('friend_request','friend_accepted','message','comment','like','gift','system')),
 entity_id uuid, title text not null, body text not null default '', is_read boolean not null default false, created_at timestamptz not null default now()
);
create index if not exists notifications_user_unread_idx on public.notifications(user_id,is_read,created_at desc);
create table if not exists public.user_settings (
 user_id uuid primary key references public.profiles(id) on delete cascade, profile_visibility text not null default 'public' check(profile_visibility in('public','friends','private')),
 allow_friend_requests boolean not null default true, allow_messages text not null default 'everyone' check(allow_messages in('everyone','friends','nobody')),
 push_enabled boolean not null default true, updated_at timestamptz not null default now()
);
create table if not exists public.audio_provider_config (
 id boolean primary key default true check(id), provider text not null default 'unconfigured' check(provider in('unconfigured','livekit','agora')),
 endpoint text, enabled boolean not null default false, updated_at timestamptz not null default now()
);
insert into public.audio_provider_config(id) values(true) on conflict(id) do nothing;
do $$
declare t text;
begin
 foreach t in array array['profile_photos','friend_requests','friendships','conversations','conversation_members','conversation_messages','post_comments','gift_catalog','gift_transfers','user_inventory','notifications','user_settings','audio_provider_config'] loop
  execute format('alter table public.%I enable row level security',t);
 end loop;
end $$;
create policy "profile photos visible to authenticated" on public.profile_photos for select to authenticated using(true);
create policy "users manage own profile photos" on public.profile_photos for all to authenticated using((select auth.uid())=user_id) with check((select auth.uid())=user_id);
create policy "friend requests participants read" on public.friend_requests for select to authenticated using((select auth.uid()) in(sender_id,receiver_id));
create policy "send friend requests" on public.friend_requests for insert to authenticated with check((select auth.uid())=sender_id and status='pending');
create policy "receiver responds to requests" on public.friend_requests for update to authenticated using((select auth.uid())=receiver_id and status='pending') with check((select auth.uid())=receiver_id and status in('accepted','declined'));
create policy "sender cancels requests" on public.friend_requests for delete to authenticated using((select auth.uid())=sender_id and status='pending');
create policy "friends list visible to owner" on public.friendships for select to authenticated using((select auth.uid())=user_id);
create policy "no direct friendship writes" on public.friendships for all to authenticated using(false) with check(false);
create policy "conversation members can read conversation" on public.conversations for select to authenticated using(exists(select 1 from public.conversation_members cm where cm.conversation_id=id and cm.user_id=(select auth.uid())));
create policy "conversation members list" on public.conversation_members for select to authenticated using(exists(select 1 from public.conversation_members cm where cm.conversation_id=conversation_id and cm.user_id=(select auth.uid())));
create policy "conversation messages visible to members" on public.conversation_messages for select to authenticated using(exists(select 1 from public.conversation_members cm where cm.conversation_id=conversation_id and cm.user_id=(select auth.uid())));
create policy "members send conversation messages" on public.conversation_messages for insert to authenticated with check(sender_id=(select auth.uid()) and exists(select 1 from public.conversation_members cm where cm.conversation_id=conversation_id and cm.user_id=(select auth.uid())));
create policy "comments readable" on public.post_comments for select to authenticated using(true);
create policy "users create comments" on public.post_comments for insert to authenticated with check(user_id=(select auth.uid()));
create policy "users delete own comments" on public.post_comments for delete to authenticated using(user_id=(select auth.uid()));
create policy "active gift catalog readable" on public.gift_catalog for select to authenticated using(is_active=true);
create policy "gift transfers visible to participants" on public.gift_transfers for select to authenticated using((select auth.uid()) in(sender_id,receiver_id));
create policy "inventory owner read" on public.user_inventory for select to authenticated using(user_id=(select auth.uid()));
create policy "notifications owner read" on public.notifications for select to authenticated using(user_id=(select auth.uid()));
create policy "notifications owner update" on public.notifications for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy "settings owner all" on public.user_settings for all to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy "audio config authenticated read" on public.audio_provider_config for select to authenticated using(true);
create or replace function public.request_friend(p_receiver_id uuid) returns uuid language plpgsql security definer set search_path=''
as $$ declare v_id uuid; begin
 if auth.uid() is null or p_receiver_id=auth.uid() then raise exception 'Invalid friend request'; end if;
 if not exists(select 1 from public.profiles where id=p_receiver_id and is_active=true) then raise exception 'User unavailable'; end if;
 insert into public.friend_requests(sender_id,receiver_id) values(auth.uid(),p_receiver_id) on conflict do nothing returning id into v_id;
 if v_id is null then raise exception 'A pending request already exists'; end if;
 insert into public.notifications(user_id,actor_id,kind,title,body) values(p_receiver_id,auth.uid(),'friend_request','Nova solicitação de amizade','Alguém quer adicionar você.');
 return v_id; end $$;
revoke all on function public.request_friend(uuid) from public,anon; grant execute on function public.request_friend(uuid) to authenticated;
create or replace function public.respond_friend_request(p_request_id uuid,p_accept boolean) returns void language plpgsql security definer set search_path=''
as $$ declare v_sender uuid; begin
 update public.friend_requests set status=case when p_accept then 'accepted' else 'declined' end,updated_at=now()
 where id=p_request_id and receiver_id=auth.uid() and status='pending' returning sender_id into v_sender;
 if v_sender is null then raise exception 'Request not found or already answered'; end if;
 if p_accept then
 insert into public.friendships(user_id,friend_id) values(auth.uid(),v_sender),(v_sender,auth.uid()) on conflict do nothing;
 insert into public.notifications(user_id,actor_id,kind,title,body) values(v_sender,auth.uid(),'friend_accepted','Solicitação aceita','Agora vocês são amigos.');
 end if; end $$;
revoke all on function public.respond_friend_request(uuid,boolean) from public,anon; grant execute on function public.respond_friend_request(uuid,boolean) to authenticated;
create or replace function public.open_direct_conversation(p_other_user uuid) returns uuid language plpgsql security definer set search_path=''
as $$ declare v_id uuid; begin
 if auth.uid() is null or p_other_user=auth.uid() then raise exception 'Invalid conversation'; end if;
 if not exists(select 1 from public.profiles where id=p_other_user and is_active=true) then raise exception 'User unavailable'; end if;
 select c.id into v_id from public.conversations c where not c.is_group
 and exists(select 1 from public.conversation_members a where a.conversation_id=c.id and a.user_id=auth.uid())
 and exists(select 1 from public.conversation_members b where b.conversation_id=c.id and b.user_id=p_other_user)
 and (select count(*) from public.conversation_members z where z.conversation_id=c.id)=2 limit 1;
 if v_id is null then insert into public.conversations(created_by) values(auth.uid()) returning id into v_id;
 insert into public.conversation_members(conversation_id,user_id) values(v_id,auth.uid()),(v_id,p_other_user); end if;
 return v_id; end $$;
revoke all on function public.open_direct_conversation(uuid) from public,anon; grant execute on function public.open_direct_conversation(uuid) to authenticated;
create or replace function public.send_virtual_gift(p_receiver_id uuid,p_gift_id uuid,p_quantity integer default 1) returns uuid language plpgsql security definer set search_path=''
as $$ declare v_price bigint; v_transfer uuid; v_total bigint; begin
 if auth.uid() is null or p_receiver_id=auth.uid() or p_quantity not between 1 and 100 then raise exception 'Invalid gift transfer'; end if;
 select coin_price into v_price from public.gift_catalog where id=p_gift_id and is_active=true;
 if v_price is null then raise exception 'Gift unavailable'; end if; v_total:=v_price*p_quantity;
 update public.wallets set balance=balance-v_total,updated_at=now() where user_id=auth.uid() and balance>=v_total;
 if not found then raise exception 'Insufficient coin balance'; end if;
 insert into public.wallet_transactions(user_id,type,amount,description,currency,status) values(auth.uid(),'debit',v_total,'Envio de presente','coins','completed');
 insert into public.gift_transfers(sender_id,receiver_id,gift_id,quantity,total_coins) values(auth.uid(),p_receiver_id,p_gift_id,p_quantity,v_total) returning id into v_transfer;
 insert into public.user_inventory(user_id,gift_id,quantity) values(p_receiver_id,p_gift_id,p_quantity)
 on conflict(user_id,gift_id) do update set quantity=public.user_inventory.quantity+excluded.quantity,updated_at=now();
 insert into public.notifications(user_id,actor_id,kind,entity_id,title,body) values(p_receiver_id,auth.uid(),'gift',v_transfer,'Você recebeu um presente','Um presente chegou à sua mochila.');
 return v_transfer; end $$;
revoke all on function public.send_virtual_gift(uuid,uuid,integer) from public,anon; grant execute on function public.send_virtual_gift(uuid,uuid,integer) to authenticated;
create or replace function public.create_wallet_credit(p_user_id uuid,p_amount bigint,p_description text,p_reference text,p_currency text default 'coins') returns void language plpgsql security definer set search_path=''
as $$ begin raise exception 'Credits can only be created by a verified server payment integration'; end $$;
revoke all on function public.create_wallet_credit(uuid,bigint,text,text,text) from public,anon,authenticated;
grant select,insert,update,delete on public.profile_photos,public.friend_requests,public.friendships,public.conversations,public.conversation_members,public.conversation_messages,public.post_comments,public.gift_transfers,public.user_inventory,public.notifications,public.user_settings to authenticated;
grant select on public.gift_catalog,public.audio_provider_config to authenticated;
