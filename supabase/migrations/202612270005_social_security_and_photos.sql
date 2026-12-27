-- Follow-up hardening for social conversations and additional profile images.
drop policy if exists "conversation members list" on public.conversation_members;
create policy "conversation members list" on public.conversation_members
for select to authenticated using(user_id=(select auth.uid()));

create or replace function public.get_public_profile(p_user_id uuid)
returns table (
 id uuid, username text, display_name text, avatar_url text, bio text, country text,
 is_verified boolean, created_at timestamptz, age integer, gender text, city text,
 interests text[], relationship_status text, languages text[]
)
language sql stable security definer set search_path=''
as $$
 select p.id,p.username,p.display_name,p.avatar_url,p.bio,p.country,p.is_verified,p.created_at,
  case when d.birth_date is null then null else extract(year from age(current_date,d.birth_date))::integer end,
  case when d.show_gender then d.gender else null end,
  case when d.show_city then d.city else null end,
  case when d.show_interests then d.interests else '{}'::text[] end,
  case when d.show_relationship_status then d.relationship_status else null end,d.languages
 from public.profiles p left join public.profile_details d on d.user_id=p.id
 left join public.user_settings s on s.user_id=p.id
 where p.id=p_user_id and p.is_active=true and auth.uid() is not null
 and (coalesce(s.profile_visibility,'public')='public'
  or (s.profile_visibility='friends' and exists(select 1 from public.friendships f where f.user_id=auth.uid() and f.friend_id=p.id))
  or p.id=auth.uid());
$$;
revoke all on function public.get_public_profile(uuid) from public,anon;
grant execute on function public.get_public_profile(uuid) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('profile-photos','profile-photos',false,8388608,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
create policy "profile photos owner read" on storage.objects for select to authenticated
using(bucket_id='profile-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "profile photos owner upload" on storage.objects for insert to authenticated
with check(bucket_id='profile-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "profile photos owner update" on storage.objects for update to authenticated
using(bucket_id='profile-photos' and (storage.foldername(name))[1]=(select auth.uid())::text)
with check(bucket_id='profile-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "profile photos owner delete" on storage.objects for delete to authenticated
using(bucket_id='profile-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
