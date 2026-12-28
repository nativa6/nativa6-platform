-- Do not expose password hashes or allow anonymous execution of moderation RPCs.
revoke all on function public.set_room_password(uuid,text) from anon, public;
revoke all on function public.manage_room_member(uuid,uuid,text) from anon, public;
revoke all on function public.clear_room_messages(uuid) from anon, public;
revoke all on function public.join_voice_room(uuid,text) from anon, public;
revoke all on function public.set_room_microphone_muted(uuid,boolean) from anon, public;

grant execute on function public.set_room_password(uuid,text) to authenticated;
grant execute on function public.manage_room_member(uuid,uuid,text) to authenticated;
grant execute on function public.clear_room_messages(uuid) to authenticated;
grant execute on function public.join_voice_room(uuid,text) to authenticated;
grant execute on function public.set_room_microphone_muted(uuid,boolean) to authenticated;

revoke select on public.rooms from anon, authenticated;
grant select (
  id,owner_id,name,description,cover_url,is_live,created_at,updated_at,
  room_kind,is_locked,chair_count,is_archived
) on public.rooms to authenticated;
