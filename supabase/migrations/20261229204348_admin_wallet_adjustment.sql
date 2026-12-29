create or replace function public.admin_adjust_wallet(
  p_target_public_id bigint, p_amount bigint, p_operation text,
  p_currency text, p_description text
)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_target_user_id uuid;
  v_coins bigint := 0;
  v_diamonds bigint := 0;
  v_new_balance bigint;
  v_operation text := lower(btrim(coalesce(p_operation, '')));
  v_currency text := lower(btrim(coalesce(p_currency, '')));
  v_description text := left(btrim(coalesce(p_description, '')), 160);
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode alterar saldos.';
  end if;
  if p_target_public_id is null or p_target_public_id <= 0 then raise exception 'Informe um ID de usuário válido.'; end if;
  if p_amount is null or p_amount <= 0 or p_amount > 1000000000 then raise exception 'A quantidade deve estar entre 1 e 1.000.000.000.'; end if;
  if v_operation not in ('credit', 'debit') then raise exception 'Operação inválida.'; end if;
  if v_currency not in ('coins', 'diamonds') then raise exception 'Moeda inválida.'; end if;
  if length(v_description) = 0 then raise exception 'Informe o motivo da alteração.'; end if;
  select p.id into v_target_user_id from public.profiles p
  where p.public_id = p_target_public_id and p.is_active = true for update;
  if v_target_user_id is null then raise exception 'Não existe uma conta ativa com esse ID.'; end if;
  insert into public.wallets(user_id, balance, diamonds) values (v_target_user_id, 0, 0)
  on conflict (user_id) do nothing;
  select w.balance, w.diamonds into v_coins, v_diamonds
  from public.wallets w where w.user_id = v_target_user_id for update;
  if v_currency = 'coins' then
    if v_operation = 'debit' and v_coins < p_amount then raise exception 'Saldo insuficiente. A conta possui % moedas.', v_coins; end if;
    update public.wallets set balance = case when v_operation = 'credit' then balance + p_amount else balance - p_amount end,
      updated_at = now() where user_id = v_target_user_id returning balance into v_new_balance;
    v_coins := v_new_balance;
  else
    if v_operation = 'debit' and v_diamonds < p_amount then raise exception 'Saldo insuficiente. A conta possui % diamantes.', v_diamonds; end if;
    update public.wallets set diamonds = case when v_operation = 'credit' then diamonds + p_amount else diamonds - p_amount end,
      updated_at = now() where user_id = v_target_user_id returning diamonds into v_new_balance;
    v_diamonds := v_new_balance;
  end if;
  insert into public.wallet_transactions(user_id, type, amount, description, reference_id, currency, status)
  values (v_target_user_id,
    case when v_operation = 'credit' then 'credit'::public.transaction_type else 'debit'::public.transaction_type end,
    p_amount, 'Ajuste administrativo: ' || v_description, 'admin:' || auth.uid()::text, v_currency, 'completed');
  insert into public.admin_audit_log(actor_id, action, target_user_id, details)
  values (auth.uid(), case when v_operation = 'credit' then 'wallet_admin_credit' else 'wallet_admin_debit' end,
    v_target_user_id, jsonb_build_object('target_public_id',p_target_public_id,'amount',p_amount,
    'currency',v_currency,'operation',v_operation,'description',v_description,
    'coins_balance_after',v_coins,'diamonds_balance_after',v_diamonds));
  return jsonb_build_object('public_id',p_target_public_id,'coins_balance',v_coins,
    'diamonds_balance',v_diamonds,'currency',v_currency,'operation',v_operation,'amount',p_amount);
end;
$function$;
revoke all on function public.admin_adjust_wallet(bigint,bigint,text,text,text) from public, anon;
grant execute on function public.admin_adjust_wallet(bigint,bigint,text,text,text) to authenticated;
