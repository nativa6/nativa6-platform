
drop view if exists public.public_profiles;
create or replace function public.get_public_profile(p_user_id uuid)
returns table (
  id uuid, username text, display_name text, avatar_url text, bio text, country text,
  is_verified boolean, created_at timestamptz, age integer, gender text, city text,
  interests text[], relationship_status text, languages text[]
)
language sql stable security definer set search_path = ''
as $$
  select p.id, p.username, p.display_name, p.avatar_url, p.bio, p.country,
    p.is_verified, p.created_at,
    case when d.birth_date is null then null else extract(year from age(current_date, d.birth_date))::integer end,
    case when d.show_gender then d.gender else null end,
    case when d.show_city then d.city else null end,
    case when d.show_interests then d.interests else '{}'::text[] end,
    case when d.show_relationship_status then d.relationship_status else null end,
    d.languages
  from public.profiles p
  left join public.profile_details d on d.user_id = p.id
  where p.id = p_user_id and p.is_active = true;
$$;
revoke all on function public.get_public_profile(uuid) from public;
revoke all on function public.get_public_profile(uuid) from anon;
grant execute on function public.get_public_profile(uuid) to authenticated;
