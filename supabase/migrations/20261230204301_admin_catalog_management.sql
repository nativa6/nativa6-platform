create or replace function public.admin_save_gift_catalog(
  p_gift_id uuid,p_name text,p_coin_price bigint,p_diamond_reward bigint,p_asset_url text,p_animation_key text,p_is_active boolean
) returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_id uuid;
begin
  if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente o administrador oficial pode gerenciar presentes.'; end if;
  if p_name is null or length(btrim(p_name)) not between 1 and 80 then raise exception 'O nome deve ter entre 1 e 80 caracteres.'; end if;
  if p_coin_price is null or p_coin_price<1 then raise exception 'Preço em moedas inválido.'; end if;
  if p_diamond_reward is null or p_diamond_reward<0 then raise exception 'Recompensa em diamantes inválida.'; end if;
  if p_gift_id is null then
    insert into public.gift_catalog(name,coin_price,diamond_reward,asset_url,animation_key,is_active)
    values(btrim(p_name),p_coin_price,p_diamond_reward,nullif(btrim(coalesce(p_asset_url,'')),''),nullif(btrim(coalesce(p_animation_key,'')),''),coalesce(p_is_active,true))
    returning id into v_id;
  else
    update public.gift_catalog set name=btrim(p_name),coin_price=p_coin_price,diamond_reward=p_diamond_reward,
      asset_url=nullif(btrim(coalesce(p_asset_url,'')),''),animation_key=nullif(btrim(coalesce(p_animation_key,'')),''),
      is_active=coalesce(p_is_active,true) where id=p_gift_id returning id into v_id;
    if v_id is null then raise exception 'Presente não encontrado.'; end if;
  end if;
  return v_id;
end;
$function$;
revoke all on function public.admin_save_gift_catalog(uuid,text,bigint,bigint,text,text,boolean) from public,anon;
grant execute on function public.admin_save_gift_catalog(uuid,text,bigint,bigint,text,text,boolean) to authenticated;
