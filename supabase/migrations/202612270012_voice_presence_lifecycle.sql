create or replace function public.join_voice_room(p_room_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_locked boolean;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select owner_id,is_locked into v_owner,v_locked from public.rooms where id=p_room_id;
 if v_owner is null then raise exception 'Room not found'; end if;
 if v_locked and v_owner<>v_user and not exists(select 1 from public.room_invites where room_id=p_room_id and invited_user_id=v_user) then
   raise exception 'Esta sala está trancada';
 end if;
 insert into public.room_members(room_id,user_id,role,joined_at,left_at)
 values(p_room_id,v_user,case when v_owner=v_user then 'host'::public.room_role else 'member'::public.room_role end,now(),null)
 on conflict(room_id,user_id) do update set joined_at=now(),left_at=null;
 if not exists(select 1 from public.room_visit_sessions where room_id=p_room_id and user_id=v_user and left_at is null) then
   insert into public.room_visit_sessions(room_id,user_id) values(p_room_id,v_user);
 end if;
end; $$;
create or replace function public.leave_voice_room(p_room_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid();
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 update public.room_visit_sessions set left_at=now()
   where room_id=p_room_id and user_id=v_user and left_at is null;
 update public.room_members set seat_number=null,mic_muted=false
   where room_id=p_room_id and user_id=v_user and left_at is null;
end; $$;
revoke all on function public.join_voice_room(uuid) from public;
grant execute on function public.join_voice_room(uuid) to authenticated;
revoke all on function public.leave_voice_room(uuid) from public;
grant execute on function public.leave_voice_room(uuid) to authenticated;