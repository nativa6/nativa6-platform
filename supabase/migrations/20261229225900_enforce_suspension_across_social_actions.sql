create or replace function private.is_active_account()
returns boolean language sql stable security definer set search_path = '' as $$
 select exists(select 1 from public.profiles where id=auth.uid() and is_active=true);
$$;
revoke all on function private.is_active_account() from public,anon;
grant execute on function private.is_active_account() to authenticated;

alter policy "members send conversation messages" on public.conversation_messages
with check (
 sender_id=(select auth.uid())
 and exists(select 1 from public.conversation_members cm where cm.conversation_id=conversation_messages.conversation_id and cm.user_id=(select auth.uid()))
 and private.can_send_direct_message(conversation_messages.conversation_id,conversation_messages.sender_id)
 and private.is_active_account()
);
alter policy "users send messages" on public.messages
with check (
 (select auth.uid())=sender_id
 and type='text'::public.message_type
 and length(trim(content)) between 1 and 5000
 and (
   (recipient_id is not null and room_id is null and recipient_id<>sender_id)
   or
   (recipient_id is null and room_id is not null and exists(
     select 1 from public.room_members rm where rm.room_id=messages.room_id
       and rm.user_id=(select auth.uid()) and rm.left_at is null and rm.is_silenced=false
   ))
 )
 and private.is_active_account()
);
alter policy "users join rooms" on public.room_members
with check (
 (select auth.uid())=user_id and role='member'::public.room_role
 and exists(select 1 from public.rooms r where r.id=room_members.room_id)
 and private.is_active_account()
);
alter policy "users create rooms" on public.rooms
with check ((select auth.uid())=owner_id and private.is_active_account());

create or replace function private.enforce_posting_restriction()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and is_active=true) then raise exception 'Esta conta está suspensa.'; end if;
 if exists(select 1 from public.user_moderation_actions m where m.target_user_id=auth.uid()
   and m.action_type='posting_restriction' and m.revoked_at is null
   and (m.is_permanent or m.expires_at>now())) then
  raise exception 'Sua permissão para publicar está temporariamente suspensa.';
 end if;
 return new;
end; $$;

create or replace function public.join_voice_room(p_room_id uuid,p_password text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_locked boolean; v_hash text; v_live boolean; v_kind text; v_admin boolean:=false;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.profiles where id=v_user and is_active=true) then raise exception 'Esta conta está suspensa.'; end if;
 select owner_id,is_locked,password_hash,is_live,room_kind into v_owner,v_locked,v_hash,v_live,v_kind from public.rooms where id=p_room_id and is_archived=false for update;
 if v_owner is null then raise exception 'Room not found'; end if;
 if exists(select 1 from public.room_bans b where b.room_id=p_room_id and b.user_id=v_user and b.revoked_at is null and (b.is_permanent or b.expires_at>now())) then raise exception 'Você está impedido de entrar nesta sala.'; end if;
 select exists(select 1 from public.profiles where id=v_user and role='admin'::public.user_role) into v_admin;
 if v_kind='personal' and v_live=false and v_owner<>v_user and not v_admin then raise exception 'This personal room is closed'; end if;
 if v_locked and v_owner<>v_user and not v_admin then
  if p_password is null or v_hash is null or extensions.crypt(p_password,v_hash)<>v_hash then raise exception 'Senha da sala incorreta'; end if;
 end if;
 insert into public.room_members(room_id,user_id,role,joined_at,left_at,last_seen_at)
 values(p_room_id,v_user,case when v_owner=v_user then 'host'::public.room_role else 'member'::public.room_role end,now(),null,now())
 on conflict(room_id,user_id) do update set joined_at=now(),left_at=null,last_seen_at=now(),seat_number=null,mic_muted=true;
 insert into public.room_visit_sessions(room_id,user_id)
 select p_room_id,v_user where not exists(select 1 from public.room_visit_sessions where room_id=p_room_id and user_id=v_user and left_at is null);
 update public.rooms set is_live=true,last_activity_at=now() where id=p_room_id and room_kind='personal';
end; $$;
revoke all on function public.join_voice_room(uuid,text) from public,anon;
grant execute on function public.join_voice_room(uuid,text) to authenticated;