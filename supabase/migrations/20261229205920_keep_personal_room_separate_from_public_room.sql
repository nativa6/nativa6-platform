create or replace function public.get_or_create_personal_room()
returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_user uuid := auth.uid(); v_room uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select id into v_room from public.rooms
  where owner_id=v_user and room_kind='personal' and is_archived=false order by created_at limit 1;
  if v_room is null then
    insert into public.rooms(owner_id,name,description,room_kind)
    values(v_user,'Minha sala','Sala pessoal do usuário','personal') returning id into v_room;
  end if;
  insert into public.room_members(room_id,user_id,role,left_at)
  values(v_room,v_user,'host',null)
  on conflict(room_id,user_id) do update set role='host',left_at=null,joined_at=now();
  return v_room;
end; $function$;
