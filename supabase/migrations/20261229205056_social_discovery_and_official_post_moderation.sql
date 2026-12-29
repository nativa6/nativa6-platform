-- Nativa6: discovery by exact public ID/opposite gender and official post moderation.
create or replace function public.discover_profiles(p_query text default '')
returns table (
  id uuid,
  public_id bigint,
  username text,
  display_name text,
  avatar_url text,
  bio text,
  country text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_gender text;
  v_term text := btrim(coalesce(p_query, ''));
  v_public_id bigint;
begin
  if v_user is null then
    raise exception 'É necessário entrar na conta.';
  end if;

  select nullif(btrim(pd.gender), '')
    into v_gender
  from public.profile_details pd
  where pd.user_id = v_user;

  if v_term ~ '^[0-9]+$' then
    v_public_id := v_term::bigint;
  end if;

  return query
  select p.id, p.public_id, p.username, p.display_name, p.avatar_url, p.bio, p.country
  from public.profiles p
  left join public.profile_details pd on pd.user_id = p.id
  where p.is_active = true
    and p.id <> v_user
    and private.can_view_profile(p.id)
    and (
      (v_gender = 'Feminino' and pd.gender = 'Masculino')
      or (v_gender = 'Masculino' and pd.gender = 'Feminino')
      or (v_gender not in ('Feminino', 'Masculino') or v_gender is null)
    )
    and (
      v_term = ''
      or (v_public_id is not null and p.public_id = v_public_id)
      or (v_public_id is null and (
        p.username ilike '%' || v_term || '%'
        or p.display_name ilike '%' || v_term || '%'
      ))
    )
  order by p.created_at desc
  limit 50;
end;
$function$;

revoke all on function public.discover_profiles(text) from public, anon;
grant execute on function public.discover_profiles(text) to authenticated;

drop policy if exists "users delete own posts" on public.posts;
create policy "authors and official admin delete posts"
on public.posts for delete to authenticated
using (
  author_id = (select auth.uid())
  or (select private.is_official_admin())
);
