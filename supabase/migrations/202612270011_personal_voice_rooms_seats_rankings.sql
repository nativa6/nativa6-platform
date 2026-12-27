-- Nativa6: personal voice rooms, privacy, speaker seats and ranking foundations.
alter table public.rooms
  add column if not exists room_kind text not null default 'extra'
    check (room_kind in ('personal','extra')),
  add column if not exists is_locked boolean not null default false,
  add column if not exists chair_count integer not null default 8
    check (chair_count between 2 and 16);

create unique index if not exists rooms_one_personal_room_per_owner
  on public.rooms(owner_id) where room_kind = 'personal';

alter table public.room_members
  add column if not exists seat_number integer,
  add column if not exists mic_muted boolean not null default false,
  add constraint room_members_seat_number_range
    check (seat_number is null or seat_number between 1 and 16);

create unique index if not exists room_members_unique_active_seat
  on public.room_members(room_id, seat_number)
  where seat_number is not null and left_at is null;

create table if not exists public.room_invites (
  room_id uuid not null references public.rooms(id) on delete cascade,
  invited_user_id uuid not null references public.profiles(id) on delete cascade,
  invited_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (room_id, invited_user_id)
);
alter table public.room_invites enable row level security;

create policy "room owners manage invites"
  on public.room_invites for all to authenticated
  using (exists(select 1 from public.rooms r where r.id=room_id and r.owner_id=(select auth.uid())))
  with check (exists(select 1 from public.rooms r where r.id=room_id and r.owner_id=(select auth.uid()) and invited_by=(select auth.uid())));

create policy "invitees read own invites"
  on public.room_invites for select to authenticated
  using (invited_user_id=(select auth.uid()));

create table if not exists public.room_visit_sessions (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  duration_seconds bigint generated always as
    (case when left_at is null then 0 else greatest(0,extract(epoch from (left_at-joined_at))::bigint) end) stored
);
create index if not exists room_visit_sessions_ranking
  on public.room_visit_sessions(room_id,user_id,left_at);

alter table public.room_visit_sessions enable row level security;
create policy "room members read room visit totals"
  on public.room_visit_sessions for select to authenticated
  using (exists(select 1 from public.room_members rm where rm.room_id=room_visit_sessions.room_id and rm.user_id=(select auth.uid()) and rm.left_at is null));

create table if not exists public.room_contributions (
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  contributed_coins bigint not null default 0 check (contributed_coins >= 0),
  updated_at timestamptz not null default now(),
  primary key(room_id,user_id)
);
alter table public.room_contributions enable row level security;
create policy "room members read contribution ranking"
  on public.room_contributions for select to authenticated
  using (exists(select 1 from public.room_members rm where rm.room_id=room_contributions.room_id and rm.user_id=(select auth.uid()) and rm.left_at is null));

create or replace function public.get_or_create_personal_room()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_room uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  insert into public.rooms(owner_id,name,description,room_kind)
  values(v_user,'Sala pessoal','Sala oficial do usuário','personal')
  on conflict (owner_id) where room_kind='personal' do nothing;
  select id into v_room from public.rooms where owner_id=v_user and room_kind='personal';
  insert into public.room_members(room_id,user_id,role,left_at)
  values(v_room,v_user,'host',null)
  on conflict(room_id,user_id) do update set role='host',left_at=null,joined_at=now();
  return v_room;
end;
$$;
revoke all on function public.get_or_create_personal_room() from public;
grant execute on function public.get_or_create_personal_room() to authenticated;

create or replace function public.join_voice_room(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_owner uuid; v_locked boolean;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select owner_id,is_locked into v_owner,v_locked from public.rooms where id=p_room_id;
  if v_owner is null then raise exception 'Room not found'; end if;
  if v_locked and v_owner<>v_user and not exists(
    select 1 from public.room_invites where room_id=p_room_id and invited_user_id=v_user
  ) then raise exception 'Esta sala está trancada'; end if;
  insert into public.room_members(room_id,user_id,role,joined_at,left_at)
  values(p_room_id,v_user,case when v_owner=v_user then 'host'::public.room_role else 'member'::public.room_role end,now(),null)
  on conflict(room_id,user_id) do update set joined_at=now(),left_at=null;
  insert into public.room_visit_sessions(room_id,user_id) values(p_room_id,v_user);
end;
$$;
revoke all on function public.join_voice_room(uuid) from public;
grant execute on function public.join_voice_room(uuid) to authenticated;

create or replace function public.leave_voice_room(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  update public.room_visit_sessions set left_at=now()
    where room_id=p_room_id and user_id=v_user and left_at is null;
  update public.room_members set left_at=now(),seat_number=null,mic_muted=false
    where room_id=p_room_id and user_id=v_user;
end;
$$;
revoke all on function public.leave_voice_room(uuid) from public;
grant execute on function public.leave_voice_room(uuid) to authenticated;

create or replace function public.take_room_seat(p_room_id uuid,p_seat_number integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_chairs integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select chair_count into v_chairs from public.rooms where id=p_room_id;
  if v_chairs is null or p_seat_number<1 or p_seat_number>v_chairs then raise exception 'Cadeira inválida'; end if;
  if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) then
    raise exception 'Entre na sala antes de ocupar uma cadeira';
  end if;
  update public.room_members set seat_number=null where room_id=p_room_id and user_id=v_user;
  update public.room_members set seat_number=p_seat_number
    where room_id=p_room_id and left_at is null and seat_number is null and user_id=v_user;
  if not found then raise exception 'Não foi possível ocupar a cadeira'; end if;
exception when unique_violation then
  raise exception 'Esta cadeira já está ocupada';
end;
$$;
revoke all on function public.take_room_seat(uuid,integer) from public;
grant execute on function public.take_room_seat(uuid,integer) to authenticated;

create or replace function public.leave_room_seat(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  update public.room_members set seat_number=null
    where room_id=p_room_id and user_id=auth.uid() and left_at is null;
end;
$$;
revoke all on function public.leave_room_seat(uuid) from public;
grant execute on function public.leave_room_seat(uuid) to authenticated;
