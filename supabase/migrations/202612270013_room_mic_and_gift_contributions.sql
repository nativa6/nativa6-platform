revoke execute on function public.get_or_create_personal_room() from anon, public;
revoke execute on function public.join_voice_room(uuid) from anon, public;
revoke execute on function public.leave_voice_room(uuid) from anon, public;
revoke execute on function public.take_room_seat(uuid,integer) from anon, public;
revoke execute on function public.leave_room_seat(uuid) from anon, public;
grant execute on function public.get_or_create_personal_room() to authenticated;
grant execute on function public.join_voice_room(uuid) to authenticated;
grant execute on function public.leave_voice_room(uuid) to authenticated;
grant execute on function public.take_room_seat(uuid,integer) to authenticated;
grant execute on function public.leave_room_seat(uuid) to authenticated;

create or replace function public.set_room_microphone_muted(p_room_id uuid,p_muted boolean)
returns void language plpgsql security definer set search_path=''
as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 update public.room_members set mic_muted=p_muted
 where room_id=p_room_id and user_id=auth.uid() and left_at is null;
 if not found then raise exception 'Você não está participando desta sala'; end if;
end; $$;
revoke all on function public.set_room_microphone_muted(uuid,boolean) from anon,public;
grant execute on function public.set_room_microphone_muted(uuid,boolean) to authenticated;

create or replace function public.send_room_gift(p_room_id uuid,p_receiver_id uuid,p_gift_id uuid,p_quantity integer default 1)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_transfer uuid; v_total bigint;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) then
   raise exception 'Entre na sala antes de enviar um presente';
 end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=p_receiver_id and left_at is null) then
   raise exception 'O destinatário precisa estar na sala';
 end if;
 v_transfer:=public.send_virtual_gift(p_receiver_id,p_gift_id,p_quantity);
 select total_coins into v_total from public.gift_transfers where id=v_transfer;
 insert into public.room_contributions(room_id,user_id,contributed_coins,updated_at)
 values(p_room_id,v_user,v_total,now())
 on conflict(room_id,user_id) do update set contributed_coins=public.room_contributions.contributed_coins+excluded.contributed_coins,updated_at=now();
 return v_transfer;
end; $$;
revoke all on function public.send_room_gift(uuid,uuid,uuid,integer) from anon,public;
grant execute on function public.send_room_gift(uuid,uuid,uuid,integer) to authenticated;