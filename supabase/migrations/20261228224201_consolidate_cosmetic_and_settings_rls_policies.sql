-- Consolidate overlapping SELECT policies without weakening administrator or owner checks.
drop policy if exists "official admin manages app settings" on public.app_settings;
drop policy if exists "official admin reads app settings" on public.app_settings;
drop policy if exists "public reads android update config" on public.app_settings;
create policy "app settings visible to admin and update clients" on public.app_settings for select to authenticated using (private.is_official_admin() or setting_key='android_update');
create policy "official admin inserts app settings" on public.app_settings for insert to authenticated with check (private.is_official_admin());
create policy "official admin updates app settings" on public.app_settings for update to authenticated using (private.is_official_admin()) with check (private.is_official_admin());
create policy "official admin deletes app settings" on public.app_settings for delete to authenticated using (private.is_official_admin());

drop policy if exists "active cosmetics visible to signed in users" on public.cosmetic_catalog;
drop policy if exists "official admin manages cosmetics" on public.cosmetic_catalog;
create policy "active cosmetics visible to signed in users" on public.cosmetic_catalog for select to authenticated using (is_active=true or private.is_official_admin());
create policy "official admin inserts cosmetics" on public.cosmetic_catalog for insert to authenticated with check (private.is_official_admin());
create policy "official admin updates cosmetics" on public.cosmetic_catalog for update to authenticated using (private.is_official_admin()) with check (private.is_official_admin());
create policy "official admin deletes cosmetics" on public.cosmetic_catalog for delete to authenticated using (private.is_official_admin());

drop policy if exists "users manage own equipped cosmetics" on public.user_equipped_cosmetics;
drop policy if exists "authenticated users read active equipped cosmetics" on public.user_equipped_cosmetics;
create policy "users read own or active equipped cosmetics" on public.user_equipped_cosmetics for select to authenticated using (is_active=true or user_id=(select auth.uid()));
create policy "users insert own equipped cosmetics" on public.user_equipped_cosmetics for insert to authenticated with check (
 user_id=(select auth.uid())
 and exists(select 1 from public.cosmetic_catalog c where c.id=user_equipped_cosmetics.cosmetic_id and c.slot=user_equipped_cosmetics.slot and c.is_active=true)
 and exists(select 1 from public.user_cosmetics uc where uc.user_id=(select auth.uid()) and uc.cosmetic_id=user_equipped_cosmetics.cosmetic_id and uc.quantity>0)
);
create policy "users update own equipped cosmetics" on public.user_equipped_cosmetics for update to authenticated using (user_id=(select auth.uid())) with check (
 user_id=(select auth.uid())
 and exists(select 1 from public.cosmetic_catalog c where c.id=user_equipped_cosmetics.cosmetic_id and c.slot=user_equipped_cosmetics.slot and c.is_active=true)
 and exists(select 1 from public.user_cosmetics uc where uc.user_id=(select auth.uid()) and uc.cosmetic_id=user_equipped_cosmetics.cosmetic_id and uc.quantity>0)
);
create policy "users delete own equipped cosmetics" on public.user_equipped_cosmetics for delete to authenticated using (user_id=(select auth.uid()));
