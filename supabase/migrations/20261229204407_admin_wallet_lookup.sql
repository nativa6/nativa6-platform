create or replace function public.admin_get_wallet_by_public_id(p_target_public_id bigint)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare v_result jsonb;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode consultar saldos de usuários.';
  end if;
  if p_target_public_id is null or p_target_public_id <= 0 then raise exception 'Informe um ID de usuário válido.'; end if;
  select jsonb_build_object('id',p.id,'public_id',p.public_id,'username',p.username,
    'display_name',p.display_name,'balance',coalesce(w.balance,0),'diamonds',coalesce(w.diamonds,0))
  into v_result
  from public.profiles p left join public.wallets w on w.user_id=p.id
  where p.public_id=p_target_public_id and p.is_active=true;
  if v_result is null then raise exception 'Não existe uma conta ativa com esse ID.'; end if;
  return v_result;
end;
$function$;
revoke all on function public.admin_get_wallet_by_public_id(bigint) from public, anon;
grant execute on function public.admin_get_wallet_by_public_id(bigint) to authenticated;
