-- Keep inventory items readable after an admin disables them, and allow owners to unequip them.
drop policy if exists "active cosmetics visible to signed in users" on public.cosmetic_catalog;
create policy "active cosmetics visible to signed in users"
on public.cosmetic_catalog
for select to authenticated
using (
  is_active = true
  or private.is_official_admin()
  or exists (
    select 1
    from public.user_cosmetics uc
    where uc.cosmetic_id = cosmetic_catalog.id
      and uc.user_id = (select auth.uid())
  )
  or exists (
    select 1 from public.user_equipped_cosmetics equipped
    where equipped.cosmetic_id = cosmetic_catalog.id
      and equipped.is_active = true
  )
);

drop policy if exists "users update own equipped cosmetics" on public.user_equipped_cosmetics;
create policy "users update own equipped cosmetics"
on public.user_equipped_cosmetics
for update to authenticated
using (user_id = (select auth.uid()))
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.user_cosmetics uc
    where uc.user_id = user_equipped_cosmetics.user_id
      and uc.cosmetic_id = user_equipped_cosmetics.cosmetic_id
      and uc.quantity > 0
  )
  and exists (
    select 1 from public.cosmetic_catalog c
    where c.id = user_equipped_cosmetics.cosmetic_id
      and c.slot = user_equipped_cosmetics.slot
      and (
        user_equipped_cosmetics.is_active = false
        or c.is_active = true
      )
  )
);
