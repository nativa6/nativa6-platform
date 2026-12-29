create or replace function public.manage_room_ban(p_room_id uuid,p_target_user_id uuid,p_action text,p_expires_at timestamptz default null,p_permanent boolean default false,p_reason text default 'Moderação da sala')
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_role public.room_role; v_id uuid; v_action text:=lower(btrim(coalesce(p_action,'')));
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if v_action not in ('ban','unban') then raise exception 'Ação inválida.'; end if;
 select owner_id into v_owner from public.rooms where id=p_room_id and is_archived=false for update;
 if v_owner is null then raise exception 'Sala não encontrada.'; end if;
 select role into v_role from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null;
 if v_owner<>v_user and coalesce(v_role::text,'')<>'moderator' and not private.is_official_admin() then raise exception 'Somente o dono ou ADM da sala pode moderar.'; end if;
 if p_target_user_id=v_owner then raise exception 'Não é possível bloquear o dono da sala.'; end if;
 if v_action='unban' then
  update public.room_bans set revoked_at=now() where room_id=p_room_id and user_id=p_target_user_id and revoked_at is null;
  return gen_random_uuid();
 end if;
 if coalesce(p_permanent,false)=false and (p_expires_at is null or p_expires_at<=now()) then raise exception 'Informe uma validade futura.'; end if;
 insert into public.room_bans(room_id,user_id,banned_by,reason,is_permanent,expires_at)
 values(p_room_id,p_target_user_id,v_user,left(btrim(coalesce(p_reason,'Moderação da sala')),300),coalesce(p_permanent,false),case when coalesce(p_permanent,false) then null else p_expires_at end)
 returning id into v_id;
 update public.room_members set left_at=now(),seat_number=null,mic_muted=true where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
 return v_id;
end; $$;
revoke all on function public.manage_room_ban(uuid,uuid,text,timestamptz,boolean,text) from public,anon;
grant execute on function public.manage_room_ban(uuid,uuid,text,timestamptz,boolean,text) to authenticated;