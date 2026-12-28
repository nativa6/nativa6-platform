-- Room followers and configurable voice-room seats.
create table if not exists public.room_followers (
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (room_id, user_id)
);
alter table public.room_followers enable row level security;
grant select, insert, delete on public.room_followers to authenticated;
drop policy if exists "room followers are readable" on public.room_followers;
create policy "room followers are readable" on public.room_followers for select to authenticated using (true);
drop policy if exists "users follow rooms" on public.room_followers;
create policy "users follow rooms" on public.room_followers for insert to authenticated with check (user_id = (select auth.uid()) and exists (select 1 from public.rooms r where r.id = room_id and r.is_archived = false));
drop policy if exists "users unfollow rooms" on public.room_followers;
create policy "users unfollow rooms" on public.room_followers for delete to authenticated using (user_id = (select auth.uid()));

create or replace function public.follow_room(p_room_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.rooms where id=p_room_id and is_archived=false) then raise exception 'Sala não encontrada'; end if;
  insert into public.room_followers(room_id,user_id) values(p_room_id,v_user) on conflict do nothing;
end; $$;

create or replace function public.unfollow_room(p_room_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  delete from public.room_followers where room_id=p_room_id and user_id=v_user;
end; $$;

create unique index if not exists room_members_active_seat_unique
on public.room_members(room_id, seat_number)
where left_at is null and seat_number is not null;

create or replace function public.take_room_seat(p_room_id uuid, p_seat_number integer)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_count integer; v_locked integer[];
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select chair_count, locked_seats into v_count, v_locked from public.rooms where id=p_room_id and is_archived=false;
  if v_count is null then raise exception 'Sala não encontrada'; end if;
  if p_seat_number < 1 or p_seat_number > v_count then raise exception 'Cadeira inválida'; end if;
  if coalesce(v_locked, '{}'::integer[]) @> array[p_seat_number] then raise exception 'Esta cadeira está bloqueada'; end if;
  if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) then raise exception 'Entre na sala antes de ocupar uma cadeira'; end if;
  if exists(select 1 from public.room_members where room_id=p_room_id and seat_number=p_seat_number and left_at is null and user_id<>v_user) then raise exception 'Esta cadeira já está ocupada'; end if;
  update public.room_members set seat_number=p_seat_number where room_id=p_room_id and user_id=v_user and left_at is null;
end; $$;

create or replace function public.leave_room_seat(p_room_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  update public.room_members set seat_number=null where room_id=p_room_id and user_id=v_user and left_at is null;
end; $$;

create or replace function public.manage_room_seat(p_room_id uuid, p_seat_number integer, p_locked boolean)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_owner uuid; v_count integer; v_role public.room_role; v_locked integer[];
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select owner_id, chair_count, locked_seats into v_owner,v_count,v_locked from public.rooms where id=p_room_id and is_archived=false;
  if v_owner is null then raise exception 'Sala não encontrada'; end if;
  select role into v_role from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null;
  if v_user<>v_owner and coalesce(v_role::text,'')<>'moderator' then raise exception 'Somente o dono ou ADM pode alterar cadeiras'; end if;
  if p_seat_number < 1 or p_seat_number > v_count then raise exception 'Cadeira inválida'; end if;
  if p_locked and exists(select 1 from public.room_members where room_id=p_room_id and seat_number=p_seat_number and left_at is null) then raise exception 'Retire a pessoa da cadeira antes de bloqueá-la'; end if;
  if p_locked then
    update public.rooms set locked_seats=(select array_agg(distinct x order by x) from unnest(coalesce(v_locked,'{}'::integer[]) || p_seat_number) x) where id=p_room_id;
  else
    update public.rooms set locked_seats=array_remove(coalesce(v_locked,'{}'::integer[]),p_seat_number) where id=p_room_id;
  end if;
end; $$;

revoke all on function public.follow_room(uuid) from public, anon;
revoke all on function public.unfollow_room(uuid) from public, anon;
revoke all on function public.take_room_seat(uuid,integer) from public, anon;
revoke all on function public.leave_room_seat(uuid) from public, anon;
revoke all on function public.manage_room_seat(uuid,integer,boolean) from public, anon;
grant execute on function public.follow_room(uuid) to authenticated;
grant execute on function public.unfollow_room(uuid) to authenticated;
grant execute on function public.take_room_seat(uuid,integer) to authenticated;
grant execute on function public.leave_room_seat(uuid) to authenticated;
grant execute on function public.manage_room_seat(uuid,integer,boolean) to authenticated;
