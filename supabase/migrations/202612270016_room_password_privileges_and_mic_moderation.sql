-- Tighten privileges and remove the obsolete one-argument RPC overload.
drop function if exists public.join_voice_room(uuid);

revoke update on public.rooms from authenticated;
grant update(name,description,cover_url,updated_at) on public.rooms to authenticated;

create or replace function public.set_room_microphone_muted(p_room_id uuid,p_muted boolean)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_muted=false and exists(
    select 1 from public.room_members
    where room_id=p_room_id and user_id=auth.uid() and left_at is null and is_silenced=true
  ) then
    raise exception 'Seu microfone está bloqueado pela moderação da sala';
  end if;
  update public.room_members set mic_muted=p_muted
    where room_id=p_room_id and user_id=auth.uid() and left_at is null;
  if not found then raise exception 'Você não está participando desta sala'; end if;
end;
$$;
revoke all on function public.set_room_microphone_muted(uuid,boolean) from public;
grant execute on function public.set_room_microphone_muted(uuid,boolean) to authenticated;
