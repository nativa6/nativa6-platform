create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text,
  avatar_url text,
  bio text,
  country text,
  created_at timestamptz default now()
);

create table public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid references public.profiles(id) on delete cascade,
  addressee_id uuid references public.profiles(id) on delete cascade,
  status text not null default 'pending',
  created_at timestamptz default now(),
  unique(requester_id, addressee_id),
  check (requester_id <> addressee_id),
  check (status in ('pending', 'accepted', 'rejected'))
);

create table public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade,
  content text,
  media_url text,
  created_at timestamptz default now()
);

create table public.audio_rooms (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete cascade,
  title text not null,
  description text,
  is_active boolean default true,
  created_at timestamptz default now()
);

create table public.room_members (
  room_id uuid references public.audio_rooms(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  role text default 'listener',
  joined_at timestamptz default now(),
  primary key(room_id, user_id)
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz default now()
);

create table public.conversation_members (
  conversation_id uuid references public.conversations(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  primary key(conversation_id, user_id)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid references public.conversations(id) on delete cascade,
  sender_id uuid references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz default now()
);

create table public.wallet_accounts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  balance bigint not null default 0 check (balance >= 0),
  updated_at timestamptz default now()
);

create table public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade,
  amount bigint not null,
  transaction_type text not null,
  description text,
  created_at timestamptz default now()
);

create table public.gifts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  image_url text,
  price bigint not null check (price >= 0),
  is_active boolean default true
);

create table public.gift_sends (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid references public.profiles(id),
  receiver_id uuid references public.profiles(id),
  gift_id uuid references public.gifts(id),
  quantity integer not null default 1 check (quantity > 0),
  created_at timestamptz default now()
);

alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.posts enable row level security;
alter table public.audio_rooms enable row level security;
alter table public.room_members enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.wallet_accounts enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.gifts enable row level security;
alter table public.gift_sends enable row level security;

create policy "Profiles are viewable"
on public.profiles for select
to authenticated
using (true);

create policy "Users update own profile"
on public.profiles for update
to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

create policy "Users create own profile"
on public.profiles for insert
to authenticated
with check (auth.uid() = id);

create policy "Posts are viewable"
on public.posts for select
to authenticated
using (true);

create policy "Users create own posts"
on public.posts for insert
to authenticated
with check (auth.uid() = user_id);

create policy "Users delete own posts"
on public.posts for delete
to authenticated
using (auth.uid() = user_id);

create policy "Rooms are viewable"
on public.audio_rooms for select
to authenticated
using (true);

create policy "Users create rooms"
on public.audio_rooms for insert
to authenticated
with check (auth.uid() = owner_id);

create policy "Room members are viewable"
on public.room_members for select
to authenticated
using (true);

create policy "Conversation members view own"
on public.conversation_members for select
to authenticated
using (auth.uid() = user_id);

create policy "Messages viewable by members"
on public.messages for select
to authenticated
using (
  exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = messages.conversation_id
    and cm.user_id = auth.uid()
  )
);

create policy "Members send messages"
on public.messages for insert
to authenticated
with check (
  auth.uid() = sender_id
  and exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = messages.conversation_id
    and cm.user_id = auth.uid()
  )
);

create policy "Users view own wallet"
on public.wallet_accounts for select
to authenticated
using (auth.uid() = user_id);

create policy "Users view own transactions"
on public.wallet_transactions for select
to authenticated
using (auth.uid() = user_id);

create policy "Gifts are viewable"
on public.gifts for select
to authenticated
using (is_active = true);

create policy "Gift sends are viewable"
on public.gift_sends for select
to authenticated
using (auth.uid() = sender_id or auth.uid() = receiver_id);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, username, display_name)
  values (
    new.id,
    new.raw_user_meta_data ->> 'username',
    coalesce(new.raw_user_meta_data ->> 'display_name', 'Novo usuário')
  );

  insert into public.wallet_accounts (user_id, balance)
  values (new.id, 0);

  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();
