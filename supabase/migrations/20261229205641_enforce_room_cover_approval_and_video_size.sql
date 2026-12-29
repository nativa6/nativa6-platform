create or replace function private.guard_room_cover_approval()
returns trigger language plpgsql security definer set search_path = '' as $function$
begin
  if new.cover_url is distinct from old.cover_url
     and not private.is_official_admin()
     and not exists (
       select 1 from public.room_cover_requests r
       where r.room_id=new.id and r.owner_id=new.owner_id
         and r.cover_url=new.cover_url and r.status='approved'
     ) then
    raise exception 'A capa da sala precisa ser aprovada pelo administrador oficial.';
  end if;
  return new;
end; $function$;

drop trigger if exists rooms_require_approved_cover on public.rooms;
create trigger rooms_require_approved_cover
before update of cover_url on public.rooms
for each row execute function private.guard_room_cover_approval();
