-- Nativa6 room ownership, password access and moderation controls.
alter table public.rooms
  add column if not exists is_archived boolean not null default false,
  add column if not exists password_hash text;

alter table public.room_members
  add column if not exists is_silenced boolean not null default false;

-- Keep one canonical room per owner and archive duplicates without deleting history.
with ranked as (
  select id, owner_id,
         row_number() over (
           partition by owner_id
           order by (room_kind = 'personal') desc, created_at asc, id
         ) as rn
  from public.rooms
  where not is_archived
)
update public.rooms r
set is_archived = (ranked.rn > 1),
    room_kind = case when ranked.rn = 1 then 'personal' else r.room_kind end
from ranked
where r.id = ranked.id;

drop index if exists public.rooms_one_personal_room_per_owner;
create unique index if not exists rooms_one_active_room_per_owner
  on public.rooms(owner_id) where is_archived = false;

-- Locking and password hashes can only be changed by the owner-only RPC.
revoke update on public.rooms from authenticated;
grant update(name,description,cover_url,updated_at) on public.rooms to authenticated;

create or replace function public.get_or_create_personal_room()
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_room uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select id into v_room from public.rooms
    where owner_id=v_user and is_archived=false order by created_at limit 1;
  if v_room is null then
    insert into public.rooms(owner_id,name,description,room_kind)
    values(v_user,'Minha sala','Sala oficial do usuário','personal')
    returning id into v_room;
  end if;
  insert into public.room_members(room_id,user_id,role,left_at)
  values(v_room,v_user,'host',null)
  on conflict(room_id,user_id) do update set role='host',left_at=null,joined_at=now();
  return v_room;
end;
$$;
revoke all on function public.get_or_create_personal_room() from public;
grant execute on function public.get_or_create_personal_room() to authenticated;

create or replace function public.set_room_password(p_room_id uuid,p_password text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.rooms where id=p_room_id and owner_id=auth.uid() and is_archived=false) then
    raise exception 'Somente o dono pode alterar a senha da sala';
  end if;
  if p_password is null or p_password = '' then
    update public.rooms set is_locked=false,password_hash=null,updated_at=now() where id=p_room_id;
  else
    if p_password !~ '^[0-9]{6}$' then raise exception 'A senha deve ter exatamente seis números'; end if;
    update public.rooms
      set is_locked=true,password_hash=extensions.crypt(p_password,extensions.gen_salt('bf')),updated_at=now()
      where id=p_room_id;
  end if;
end;
$$;
revoke all on function public.set_room_password(uuid,text) from public;
grant execute on function public.set_room_password(uuid,text) to authenticated;

create or replace function public.join_voice_room(p_room_id uuid,p_password text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_locked boolean; v_hash text; v_already boolean;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select owner_id,is_locked,password_hash into v_owner,v_locked,v_hash
    from public.rooms where id=p_room_id and is_archived=false;
  if v_owner is null then raise exception 'Room not found'; end if;
  select exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) into v_already;
  if v_locked and v_owner<>v_user and not v_already then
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
  select role into v_actor_role from public.room_members
    where room_id=p_room_id and user_id=v_user and left_at is null;
  select role into v_target_role from public.room_members
    where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
  if v_target_role is null then raise exception 'Pessoa não está na sala'; end if;
  if p_target_user_id=v_owner then raise exception 'O dono da sala não pode receber moderação'; end if;
  if p_action in ('promote_admin','demote_admin') then
    if v_user<>v_owner then raise exception 'Somente o dono pode dar ou retirar o cargo de ADM'; end if;
    update public.room_members set role=case when p_action='promote_admin' then 'moderator'::public.room_role else 'member'::public.room_role end
      where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
  elsif p_action in ('silence','unsilence','remove') then
    if v_user<>v_owner and v_actor_role<>'moderator' then raise exception 'Somente o dono ou um ADM pode moderar a sala'; end if;
    if v_target_role='host' or (v_target_role='moderator' and v_user<>v_owner) then
      raise exception 'Você não pode moderar esta pessoa';
    end if;
    if p_action='silence' then
      update public.room_members set is_silenced=true where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    elsif p_action='unsilence' then
      update public.room_members set is_silenced=false where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    else
      update public.room_members set left_at=now(),seat_number=null,mic_muted=true
        where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
      update public.room_visit_sessions set left_at=now()
        where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
    end if;
  else
    raise exception 'Ação de moderação inválida';
  end if;
end;
$$;
revoke all on function public.manage_room_member(uuid,uuid,text) from public;
grant execute on function public.manage_room_member(uuid,uuid,text) to authenticated;

create or replace function public.clear_room_messages(p_room_id uuid)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_user uuid:=auth.uid(); v_deleted integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.rooms where id=p_room_id and owner_id=v_user and is_archived=false)
     and not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null and role='moderator') then
    raise exception 'Somente o dono ou um ADM pode limpar as mensagens';
  end if;
  delete from public.messages where room_id=p_room_id;
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;
revoke all on function public.clear_room_messages(uuid) from public;
grant execute on function public.clear_room_messages(uuid) to authenticated;

drop policy if exists "users send messages" on public.messages;
create policy "users send messages"
  on public.messages for insert to authenticated
  with check (
    (select auth.uid())=sender_id
    and type='text'::public.message_type
    and length(trim(content)) between 1 and 5000
    and (
      (recipient_id is not null and room_id is null and recipient_id<>sender_id)
      or
      (recipient_id is null and room_id is not null and exists(
        select 1 from public.room_members rm
        where rm.room_id=messages.room_id and rm.user_id=(select auth.uid())
          and rm.left_at is null and rm.is_silenced=false
      ))
    )
  );

drop policy if exists "rooms readable" on public.rooms;
create policy "rooms readable"
  on public.rooms for select to authenticated
  using (is_archived=false);
