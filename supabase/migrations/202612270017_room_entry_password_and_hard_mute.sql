-- Require password on each locked-room entry and mark silenced members muted.
create or replace function public.join_voice_room(p_room_id uuid,p_password text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_locked boolean; v_hash text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select owner_id,is_locked,password_hash into v_owner,v_locked,v_hash
    from public.rooms where id=p_room_id and is_archived=false;
  if v_owner is null then raise exception 'Room not found'; end if;
  if v_locked and v_owner<>v_user then
    if p_password is null or v_hash is null or extensions.crypt(p_password,v_hash) <> v_hash then
      raise exception 'Senha da sala incorreta';
    end if;
  end if;
  insert into public.room_members(room_id,user_id,role,joined_at,left_at)
  values(p_room_id,v_user,case when v_owner=v_user then 'host'::public.room_role else 'member'::public.room_role end,now(),null)
  on conflict(room_id,user_id) do update set joined_at=now(),left_at=null;
  if not exists(select 1 from public.room_visit_sessions where room_id=p_room_id and user_id=v_user and left_at is null) then
    insert into public.room_visit_sessions(room_id,user_id) values(p_room_id,v_user);
  end if;
end;
$$;
revoke all on function public.join_voice_room(uuid,text) from public;
grant execute on function public.join_voice_room(uuid,text) to authenticated;

create or replace function public.manage_room_member(
  p_room_id uuid,p_target_user_id uuid,p_action text
) returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_actor_role public.room_role; v_target_role public.room_role;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select owner_id into v_owner from public.rooms where id=p_room_id and is_archived=false;
  if v_owner is null then raise exception 'Sala não encontrada'; end if;
  select role into v_actor_role from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null;
  select role into v_target_role from public.room_members where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
  if v_target_role is null then raise exception 'Pessoa não está na sala'; end if;
  if p_target_user_id=v_owner then raise exception 'O dono da sala não pode receber moderação'; end if;
  if p_action in ('promote_admin','demote_admin') then
    if v_user<>v_owner then raise exception 'Somente o dono pode dar ou retirar o cargo de ADM'; end if;
    update public.room_members set role=case when p_action='promote_admin' then 'moderator'::public.room_role else 'member'::public.room_role end
      where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
  elsif p_action in ('silence','unsilence','remove') then
    if v_user<>v_owner and v_actor_role<>'moderator' then raise exception 'Somente o dono ou um ADM pode moderar a sala'; end if;
    if v_target_role='host' or (v_target_role='moderator' and v_user<>v_owner) then raise exception 'Você não pode moderar esta pessoa'; end if;
    if p_action='silence' then
      update public.room_members set is_silenced=true,mic_muted=true where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    elsif p_action='unsilence' then
      update public.room_members set is_silenced=false where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    else
      update public.room_members set left_at=now(),seat_number=null,mic_muted=true where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
      update public.room_visit_sessions set left_at=now() where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    end if;
  else
    raise exception 'Ação de moderação inválida';
  end if;
end;
$$;
revoke all on function public.manage_room_member(uuid,uuid,text) from public;
grant execute on function public.manage_room_member(uuid,uuid,text) to authenticated;
