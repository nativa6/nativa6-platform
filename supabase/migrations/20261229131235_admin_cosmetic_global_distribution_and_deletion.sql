create or replace function public.grant_cosmetic_to_all(p_cosmetic_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_name text;
  v_granted integer := 0;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode distribuir acessórios.';
  end if;

  select c.name into v_name
  from public.cosmetic_catalog c
  where c.id = p_cosmetic_id and c.is_active = true
  for update;

  if not found then
    raise exception 'Acessório não encontrado ou está desativado.';
  end if;

  update public.cosmetic_catalog
  set metadata = jsonb_set(coalesce(metadata, '{}'::jsonb), '{auto_grant}', 'true'::jsonb, true),
      updated_at = now()
  where id = p_cosmetic_id;

  insert into public.user_cosmetics(user_id, cosmetic_id, quantity, acquired_at)
  select p.id, p_cosmetic_id, 1, now()
  from public.profiles p
  on conflict (user_id, cosmetic_id) do nothing;

  get diagnostics v_granted = row_count;

  insert into public.admin_audit_log(actor_id, action, details)
  values (
    auth.uid(),
    'cosmetic_granted_to_all',
    jsonb_build_object('cosmetic_id', p_cosmetic_id, 'name', v_name, 'new_grants', v_granted)
  );

  return v_granted;
end;
$function$;

revoke all on function public.grant_cosmetic_to_all(uuid) from public, anon;
grant execute on function public.grant_cosmetic_to_all(uuid) to authenticated;

create or replace function public.delete_cosmetic_from_platform(p_cosmetic_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_name text;
  v_asset_url text;
  v_inventory_removed integer := 0;
  v_equipped_removed integer := 0;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode excluir acessórios.';
  end if;

  select c.name, c.asset_url
  into v_name, v_asset_url
  from public.cosmetic_catalog c
  where c.id = p_cosmetic_id
  for update;

  if not found then
    raise exception 'Acessório não encontrado.';
  end if;

  delete from public.user_equipped_cosmetics
  where cosmetic_id = p_cosmetic_id;
  get diagnostics v_equipped_removed = row_count;

  delete from public.user_cosmetics
  where cosmetic_id = p_cosmetic_id;
  get diagnostics v_inventory_removed = row_count;

  delete from public.cosmetic_catalog
  where id = p_cosmetic_id;

  insert into public.admin_audit_log(actor_id, action, details)
  values (
    auth.uid(),
    'cosmetic_deleted_globally',
    jsonb_build_object(
      'cosmetic_id', p_cosmetic_id,
      'name', v_name,
      'inventory_rows_removed', v_inventory_removed,
      'equipped_rows_removed', v_equipped_removed
    )
  );

  return v_asset_url;
end;
$function$;

revoke all on function public.delete_cosmetic_from_platform(uuid) from public, anon;
grant execute on function public.delete_cosmetic_from_platform(uuid) to authenticated;
