-- Expose only the authenticated caller's own administrative role.
-- This avoids direct reads of the protected user_roles table by moderators.
create or replace function public.get_my_admin_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (
      select r.role
      from public.user_roles as r
      where r.user_id = auth.uid()
      limit 1
    ),
    (
      select case
        when p.public_id = 1 and p.role::text = 'admin' then 'admin'
        else 'user'
      end
      from public.profiles as p
      where p.id = auth.uid()
    ),
    'user'
  );
$$;

revoke all on function public.get_my_admin_role() from public, anon;
grant execute on function public.get_my_admin_role() to authenticated;
