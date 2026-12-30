create policy "official admins can read all gifts"
on public.gift_catalog
for select
to authenticated
using (private.is_official_admin());

create policy "official admins can update gifts"
on public.gift_catalog
for update
to authenticated
using (private.is_official_admin())
with check (private.is_official_admin());
