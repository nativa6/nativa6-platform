-- Profile visit history. Room chat already has secure RLS policies.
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
