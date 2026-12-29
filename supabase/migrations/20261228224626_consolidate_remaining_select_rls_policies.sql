-- Remove overlapping SELECT policies while preserving owner/invitee access.
drop policy if exists "no direct friendship writes" on public.friendships;

drop policy if exists "users manage own profile photos" on public.profile_photos;
create policy "users insert own profile photos" on public.profile_photos for insert to authenticated with check (user_id=(select auth.uid()));
create policy "users update own profile photos" on public.profile_photos for update to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy "users delete own profile photos" on public.profile_photos for delete to authenticated using (user_id=(select auth.uid()));

drop policy if exists "invitees read own invites" on public.room_invites;
drop policy if exists "room owners manage invites" on public.room_invites;
create policy "invitees and room owners read invites" on public.room_invites for select to authenticated using (
 invited_user_id=(select auth.uid()) or exists(select 1 from public.rooms r where r.id=room_invites.room_id and r.owner_id=(select auth.uid()))
);
create policy "room owners insert invites" on public.room_invites for insert to authenticated with check (
 invited_by=(select auth.uid()) and exists(select 1 from public.rooms r where r.id=room_invites.room_id and r.owner_id=(select auth.uid()))
);
create policy "room owners update invites" on public.room_invites for update to authenticated using (
 exists(select 1 from public.rooms r where r.id=room_invites.room_id and r.owner_id=(select auth.uid()))
) with check (
 invited_by=(select auth.uid()) and exists(select 1 from public.rooms r where r.id=room_invites.room_id and r.owner_id=(select auth.uid()))
);
create policy "room owners delete invites" on public.room_invites for delete to authenticated using (
 exists(select 1 from public.rooms r where r.id=room_invites.room_id and r.owner_id=(select auth.uid()))
);
