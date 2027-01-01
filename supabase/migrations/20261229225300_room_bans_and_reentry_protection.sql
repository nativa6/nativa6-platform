create table if not exists public.room_bans (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.rooms(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 banned_by uuid not null references public.profiles(id),
 reason text not null default 'Moderação da sala',
 is_permanent boolean not null default false,
 expires_at timestamptz,
 created_at timestamptz not null default now(),
 revoked_at timestamptz,
 check (is_permanent or expires_at is not null)
);
create index if not exists room_bans_active_idx on public.room_bans(room_id,user_id,expires_at) where revoked_at is null;
alter table public.room_bans enable row level security;
drop policy if exists room_bans_staff_read on public.room_bans;
create policy room_bans_staff_read on public.room_bans for select to authenticated using (
 private.is_official_admin() or exists(select 1 from public.rooms r where r.id=room_bans.room_id and r.owner_id=auth.uid())
 or exists(select 1 from public.room_members m where m.room_id=room_bans.room_id and m.user_id=auth.uid() and m.left_at is null and m.role in ('host','moderator'))
);

create or replace function public.manage_room_ban(p_room_id uuid,p_target_user_id uuid,p_action text,p_expires_at timestamptz default null,p_permanent boolean default false,p_reason text default 'Moderação da sala')
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_role public.room_role; v_id uuid; v_action text:=lower(btrim(coalesce(p_action,'')));
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if v_action not in ('ban','unban') then raise exception 'Ação inválida.'; end if;
 select owner_id into v_owner from public.rooms where id=p_room_id and is_archived=false for update;
 if v_owner is null then raise exception 'Sala não encontrada.'; end if;
 select role into v_role from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null;
 if v_owner<>v_user and v_role<>'moderator' and not private.is_official_admin() then raise exception 'Somente o dono ou ADM da sala pode moderar.'; end if;
 if p_target_user_id=v_owner then raise exception 'Não é possível bloquear o dono da sala.'; end if;
 if v_action='unban' then
  update public.room_bans set revoked_at=now() where room_id=p_room_id and user_id=p_target_user_id and revoked_at is null;
  return gen_random_uuid();
 end if;
 if coalesce(p_permanent,false)=false and (p_expires_at is null or p_expires_at<=now()) then raise exception 'Informe uma validade futura.'; end if;
 insert into public.room_bans(room_id,user_id,banned_by,reason,is_permanent,expires_at)
 values(p_room_id,p_target_user_id,v_user,left(btrim(coalesce(p_reason,'Moderação da sala')),300),coalesce(p_permanent,false),case when coalesce(p_permanent,false) then null else p_expires_at end)
 returning id into v_id;
 update public.room_members set left_at=now(),seat_number=null,mic_muted=true
 where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
 return v_id;
end; $$;
revoke all on function public.manage_room_ban(uuid,uuid,text,timestamptz,boolean,text) from public,anon;
grant execute on function public.manage_room_ban(uuid,uuid,text,timestamptz,boolean,text) to authenticated;

create or replace function public.join_voice_room(p_room_id uuid,p_password text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_owner uuid; v_locked boolean; v_hash text; v_live boolean; v_kind text; v_admin boolean:=false;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 select owner_id,is_locked,password_hash,is_live,room_kind into v_owner,v_locked,v_hash,v_live,v_kind
 from public.rooms where id=p_room_id and is_archived=false for update;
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