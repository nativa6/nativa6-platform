drop index if exists public.rooms_one_active_room_per_owner;
create unique index if not exists rooms_one_active_room_per_owner_kind
  on public.rooms(owner_id, room_kind) where is_archived = false;

create or replace function public.create_public_voice_room(p_name text,p_description text default '')
returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_user uuid := auth.uid(); v_room uuid; v_name text := btrim(coalesce(p_name,'')); v_description text := btrim(coalesce(p_description,''));
begin
  if v_user is null then raise exception 'É necessário entrar na conta.'; end if;
  if length(v_name)<3 or length(v_name)>48 then raise exception 'O nome da sala precisa ter de 3 a 48 caracteres.'; end if;
  if length(v_description)>180 then raise exception 'A descrição pode ter até 180 caracteres.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_user::text,0));
  if exists(select 1 from public.rooms where owner_id=v_user and room_kind='extra' and is_archived=false) then
    raise exception 'Você já possui uma sala pública. Use a sala existente.';
  end if;
  insert into public.rooms(owner_id,name,description,room_kind,is_live,is_archived,last_activity_at)
  values(v_user,v_name,v_description,'extra',true,false,now()) returning id into v_room;
  insert into public.room_members(room_id,user_id,role,joined_at,left_at,last_seen_at)
  values(v_room,v_user,'host',now(),null,now())
  on conflict(room_id,user_id) do update set role='host',joined_at=now(),left_at=null,last_seen_at=now();
  return v_room;
end; $function$;

create or replace function public.set_voice_room_live(p_room_id uuid,p_is_live boolean)
returns void language plpgsql security definer set search_path = '' as $function$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'É necessário entrar na conta.'; end if;
  if not exists(select 1 from public.rooms where id=p_room_id and owner_id=v_user and is_archived=false) then
    raise exception 'Somente o dono pode abrir ou fechar esta sala.';
  end if;
  update public.rooms set is_live=p_is_live,last_activity_at=now(),updated_at=now() where id=p_room_id;
  if not p_is_live then
    update public.room_members set left_at=now(),seat_number=null,mic_muted=true,last_seen_at=now()
    where room_id=p_room_id and left_at is null;
    update public.room_visit_sessions set left_at=now() where room_id=p_room_id and left_at is null;
  end if;
end; $function$;

revoke all on function public.create_public_voice_room(text,text) from public,anon;
grant execute on function public.create_public_voice_room(text,text) to authenticated;
revoke all on function public.set_voice_room_live(uuid,boolean) from public,anon;
grant execute on function public.set_voice_room_live(uuid,boolean) to authenticated;
