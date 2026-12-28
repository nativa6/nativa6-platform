-- Persist per-seat locks and support room layouts with 2 to 30 chairs.
alter table public.rooms
  add column if not exists locked_seats integer[] not null default '{}';

alter table public.rooms drop constraint if exists rooms_chair_count_check;
alter table public.rooms add constraint rooms_chair_count_check check (chair_count between 2 and 30);

alter table public.room_members drop constraint if exists room_members_seat_number_range;
alter table public.room_members add constraint room_members_seat_number_range check (seat_number is null or seat_number between 1 and 30);

create or replace function public.set_room_seat_lock(p_room_id uuid,p_seat_number integer,p_locked boolean)
returns void language plpgsql security definer set search_path=''
as $$
declare v_owner uuid; v_role public.room_role; v_count integer; v_locked integer[];
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select owner_id,chair_count,locked_seats into v_owner,v_count,v_locked from public.rooms where id=p_room_id and is_archived=false for update;
 if v_owner is null then raise exception 'Sala não encontrada'; end if;
 select role into v_role from public.room_members where room_id=p_room_id and user_id=auth.uid() and left_at is null;
 if auth.uid()<>v_owner and v_role<>'moderator' then raise exception 'Somente o dono ou um ADM pode bloquear cadeiras'; end if;
 if p_seat_number<1 or p_seat_number>v_count then raise exception 'Cadeira inválida'; end if;
 if exists(select 1 from public.room_members where room_id=p_room_id and seat_number=p_seat_number and left_at is null) then
   raise exception 'Retire a pessoa da cadeira antes de bloqueá-la';
 end if;
 if p_locked then
   update public.rooms set locked_seats=array(select distinct x from unnest(coalesce(v_locked,'{}')||p_seat_number) x order by x) where id=p_room_id;
 else
   update public.rooms set locked_seats=array_remove(coalesce(v_locked,'{}'),p_seat_number) where id=p_room_id;
 end if;
end; $$;
revoke all on function public.set_room_seat_lock(uuid,integer,boolean) from public,anon;
grant execute on function public.set_room_seat_lock(uuid,integer,boolean) to authenticated;

create or replace function public.set_room_chair_count(p_room_id uuid,p_count integer)
returns void language plpgsql security definer set search_path=''
as $$
declare v_owner uuid; v_role public.room_role;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if p_count<2 or p_count>30 then raise exception 'A sala deve ter de 2 a 30 cadeiras'; end if;
 select owner_id into v_owner from public.rooms where id=p_room_id and is_archived=false;
 if v_owner is null then raise exception 'Sala não encontrada'; end if;
 select role into v_role from public.room_members where room_id=p_room_id and user_id=auth.uid() and left_at is null;
 if auth.uid()<>v_owner and v_role<>'moderator' then raise exception 'Somente o dono ou um ADM pode alterar as cadeiras'; end if;
 if exists(select 1 from public.room_members where room_id=p_room_id and left_at is null and seat_number>p_count) then
   raise exception 'Há pessoas ocupando cadeiras acima desse limite';
 end if;
 update public.rooms set chair_count=p_count,locked_seats=array(select x from unnest(locked_seats) x where x<=p_count) where id=p_room_id;
end; $$;
revoke all on function public.set_room_chair_count(uuid,integer) from public,anon;
grant execute on function public.set_room_chair_count(uuid,integer) to authenticated;

create or replace function public.take_room_seat(p_room_id uuid,p_seat_number integer)
returns void language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_chairs integer; v_locked integer[];
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select chair_count,locked_seats into v_chairs,v_locked from public.rooms where id=p_room_id and is_archived=false;
 if v_chairs is null or p_seat_number<1 or p_seat_number>v_chairs then raise exception 'Cadeira inválida'; end if;
 if p_seat_number=any(coalesce(v_locked,'{}')) then raise exception 'Esta cadeira está bloqueada pelo dono ou ADM'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) then raise exception 'Entre na sala antes de ocupar uma cadeira'; end if;
 update public.room_members set seat_number=null where room_id=p_room_id and user_id=v_user and left_at is null;
 update public.room_members set seat_number=p_seat_number where room_id=p_room_id and user_id=v_user and left_at is null;
 if not found then raise exception 'Não foi possível ocupar a cadeira'; end if;
exception when unique_violation then raise exception 'Esta cadeira já está ocupada';
end; $$;
revoke all on function public.take_room_seat(uuid,integer) from public,anon;
grant execute on function public.take_room_seat(uuid,integer) to authenticated;

grant select (locked_seats) on public.rooms to authenticated;
