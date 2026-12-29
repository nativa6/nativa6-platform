
create or replace function public.publish_cosmetic_for_user(
  p_name text,
  p_slot text,
  p_description text,
  p_asset_url text,
  p_animation_key text,
  p_metadata jsonb,
  p_grant_to_all boolean,
  p_target_public_id bigint
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_id uuid;
  v_target_user_id uuid;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode publicar acessórios.';
  end if;

  if p_name is null or length(btrim(p_name)) not between 1 and 80 then
    raise exception 'O nome deve ter entre 1 e 80 caracteres.';
  end if;

  if p_slot not in ('frame','entry_effect','profile_badge','banner') then
    raise exception 'Categoria de acessório inválida.';
  end if;

  if p_asset_url is null
     or p_asset_url not like 'https://gxjtqltkcfmuerngucba.supabase.co/storage/v1/object/public/cosmetics/%' then
    raise exception 'O arquivo precisa estar no armazenamento público de cosméticos do Nativa6.';
  end if;

  if coalesce(p_grant_to_all, false) = false and p_target_public_id is null then
    raise exception 'Informe o ID do usuário que receberá o acessório.';
  end if;

  if coalesce(p_grant_to_all, false) = false then
    select p.id into v_target_user_id
    from public.profiles p
    where p.public_id = p_target_public_id and p.is_active = true
    for update;

    if v_target_user_id is null then
      raise exception 'Não existe uma conta ativa com esse ID.';
    end if;
  end if;

  insert into public.cosmetic_catalog (
    name, slot, description, asset_url, animation_key, metadata, is_active, created_by
  )
  values (
    btrim(p_name), p_slot, coalesce(btrim(p_description), ''), p_asset_url,
    nullif(btrim(coalesce(p_animation_key, '')), ''),
    coalesce(p_metadata, '{}'::jsonb) || jsonb_build_object('auto_grant', coalesce(p_grant_to_all, false)),
    true, auth.uid()
  )
  returning id into v_id;

  if coalesce(p_grant_to_all, false) then
    insert into public.user_cosmetics (user_id, cosmetic_id, quantity, acquired_at)
    select p.id, v_id, 1, now()
    from public.profiles p
    where p.is_active = true
    on conflict (user_id, cosmetic_id) do nothing;
  else
    insert into public.user_cosmetics (user_id, cosmetic_id, quantity, acquired_at)
    values (v_target_user_id, v_id, 1, now())
    on conflict (user_id, cosmetic_id) do nothing;
  end if;

  insert into public.admin_audit_log(actor_id, action, details)
  values (
    auth.uid(),
    case when coalesce(p_grant_to_all, false) then 'cosmetic_published_to_all' else 'cosmetic_published_to_user' end,
    jsonb_build_object(
      'cosmetic_id', v_id,
      'target_public_id', case when coalesce(p_grant_to_all, false) then null else p_target_public_id end,
      'slot', p_slot,
      'name', btrim(p_name)
    )
  );

  return v_id;
end;
$function$;

revoke all on function public.publish_cosmetic_for_user(text,text,text,text,text,jsonb,boolean,bigint) from public, anon;
grant execute on function public.publish_cosmetic_for_user(text,text,text,text,text,jsonb,boolean,bigint) to authenticated;

create or replace function public.grant_cosmetic_to_user(
  p_cosmetic_id uuid,
  p_target_public_id bigint
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid;
  v_name text;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode enviar acessórios.';
  end if;

  select p.id into v_user_id
  from public.profiles p
  where p.public_id = p_target_public_id and p.is_active = true
  for update;

  if v_user_id is null then
    raise exception 'Não existe uma conta ativa com esse ID.';
  end if;

  select c.name into v_name
  from public.cosmetic_catalog c
  where c.id = p_cosmetic_id and c.is_active = true
  for update;

  if not found then
    raise exception 'Acessório não encontrado ou está desativado.';
  end if;

  insert into public.user_cosmetics(user_id, cosmetic_id, quantity, acquired_at)
  values (v_user_id, p_cosmetic_id, 1, now())
  on conflict (user_id, cosmetic_id) do nothing;

  insert into public.admin_audit_log(actor_id, action, details)
  values (
    auth.uid(),
    'cosmetic_granted_to_user',
    jsonb_build_object('cosmetic_id', p_cosmetic_id, 'target_public_id', p_target_public_id, 'name', v_name)
  );

  return true;
end;
$function$;

revoke all on function public.grant_cosmetic_to_user(uuid,bigint) from public, anon;
grant execute on function public.grant_cosmetic_to_user(uuid,bigint) to authenticated;
