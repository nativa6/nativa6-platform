begin;
create or replace function public.admin_list_room_members(p_room_id uuid)
returns table (
  user_id uuid, public_id bigint, username text, display_name text,
  avatar_url text, room_role text, joined_at timestamptz, seat_number integer
)
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_moderator() then
    raise exception 'Acesso administrativo não autorizado.';
  end if;
  if not exists (select 1 from public.rooms r where r.id=p_room_id and r.is_archived=false) then
    raise exception 'Sala não encontrada ou arquivada.';
  end if;
  return query
  select rm.user_id,p.public_id::bigint,p.username::text,p.display_name::text,
    p.avatar_url::text,rm.role::text,rm.joined_at,rm.seat_number
  from public.room_members rm
  join public.profiles p on p.id=rm.user_id
  where rm.room_id=p_room_id and rm.left_at is null
  order by rm.joined_at asc;
end;
$$;

create or replace function public.admin_list_room_messages(p_room_id uuid,p_limit integer default 50)
returns table (
  message_id uuid, sender_id uuid, sender_public_id bigint,
  sender_username text, content text, created_at timestamptz
)
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_moderator() then
    raise exception 'Acesso administrativo não autorizado.';
  end if;
  if not exists (select 1 from public.rooms r where r.id=p_room_id and r.is_archived=false) then
    raise exception 'Sala não encontrada ou arquivada.';
  end if;
  return query
  select m.id,m.sender_id,p.public_id::bigint,p.username::text,m.content::text,m.created_at
  from public.messages m
  left join public.profiles p on p.id=m.sender_id
  where m.room_id=p_room_id
  order by m.created_at desc
  limit greatest(1,least(coalesce(p_limit,50),100));
end;
$$;

revoke all on function public.admin_list_room_members(uuid) from public,anon;
revoke all on function public.admin_list_room_messages(uuid,integer) from public,anon;
grant execute on function public.admin_list_room_members(uuid) to authenticated;
grant execute on function public.admin_list_room_messages(uuid,integer) to authenticated;
commit;