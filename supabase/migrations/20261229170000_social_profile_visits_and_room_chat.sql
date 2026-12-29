-- Social discovery, room chat permissions, and profile visit history.
-- Room messages are kept in the existing messages table for compatibility.
alter table public.messages
  add column if not exists room_id uuid references public.rooms(id) on delete cascade,
  add column if not exists type text not null default 'text';

create index if not exists messages_room_created_at_idx
  on public.messages(room_id, created_at desc)
  where room_id is not null;

drop policy if exists "room members read room messages" on public.messages;
create policy "room members read room messages"
  on public.messages for select to authenticated
  using (
    room_id is not null and exists (
      select 1 from public.room_members rm
      where rm.room_id = messages.room_id
        and rm.user_id = (select auth.uid())
        and rm.left_at is null
    )
  );

drop policy if exists "active room members send room messages" on public.messages;
create policy "active room members send room messages"
  on public.messages for insert to authenticated
  with check (
    room_id is not null
    and sender_id = (select auth.uid())
    and exists (
      select 1 from public.room_members rm
      where rm.room_id = messages.room_id
        and rm.user_id = (select auth.uid())
        and rm.left_at is null
    )
  );

create table if not exists public.profile_visits (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  visitor_id uuid not null references public.profiles(id) on delete cascade,
  visited_at timestamptz not null default now(),
  constraint profile_visits_not_self check (profile_id <> visitor_id)
);
create index if not exists profile_visits_profile_recent_idx
  on public.profile_visits(profile_id, visited_at desc);
create index if not exists profile_visits_visitor_idx
  on public.profile_visits(visitor_id);

alter table public.profile_visits enable row level security;
drop policy if exists "users register own profile visits" on public.profile_visits;
create policy "users register own profile visits"
  on public.profile_visits for insert to authenticated
  with check (visitor_id = (select auth.uid()) and profile_id <> (select auth.uid()));
drop policy if exists "profile owners read visitors" on public.profile_visits;
create policy "profile owners read visitors"
  on public.profile_visits for select to authenticated
  using (profile_id = (select auth.uid()));

grant select, insert on public.profile_visits to authenticated;
grant select, insert on public.messages to authenticated;
