create or replace function public.invite_user_to_room(p_room_id uuid,p_username text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_invited uuid;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.rooms where id=p_room_id and owner_id=v_user) then
   raise exception 'Somente o dono da sala pode convidar pessoas';
 end if;
 select id into v_invited from public.profiles where lower(username)=lower(trim(p_username)) and is_active=true;
 if v_invited is null then raise exception 'Usuário não encontrado'; end if;
 if v_invited=v_user then raise exception 'Você já é o dono da sala'; end if;
 insert into public.room_invites(room_id,invited_user_id,invited_by)
 values(p_room_id,v_invited,v_user)
 on conflict(room_id,invited_user_id) do update set invited_by=v_user,created_at=now();
end; $$;
revoke all on function public.invite_user_to_room(uuid,text) from anon,public;
grant execute on function public.invite_user_to_room(uuid,text) to authenticated;