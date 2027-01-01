create or replace function public.send_virtual_gift(p_receiver_id uuid,p_gift_id uuid,p_quantity integer default 1)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_price bigint; v_diamonds bigint; v_transfer uuid; v_total bigint; v_self_gift boolean;
begin
 if v_user is null or p_receiver_id is null or p_quantity not between 1 and 100 then raise exception 'Invalid gift transfer'; end if;
 v_self_gift:=p_receiver_id=v_user;
 select coin_price,diamond_reward into v_price,v_diamonds from public.gift_catalog where id=p_gift_id and is_active=true;
 if v_price is null or v_price<=0 then raise exception 'Gift unavailable'; end if;
 v_total:=v_price*p_quantity;
 update public.wallets set balance=balance-v_total,updated_at=now() where user_id=v_user and balance>=v_total;
 if not found then raise exception 'Insufficient coin balance'; end if;
 insert into public.wallet_transactions(user_id,type,amount,description,currency,status)
 values(v_user,'debit',v_total,case when v_self_gift then 'Presente comprado para a própria mochila' else 'Envio de presente' end,'coins','completed');
 insert into public.gift_transfers(sender_id,receiver_id,gift_id,quantity,total_coins)
 values(v_user,p_receiver_id,p_gift_id,p_quantity,v_total) returning id into v_transfer;
 insert into public.user_inventory(user_id,gift_id,quantity) values(p_receiver_id,p_gift_id,p_quantity)
 on conflict(user_id,gift_id) do update set quantity=public.user_inventory.quantity+excluded.quantity,updated_at=now();
 if not v_self_gift and v_diamonds>0 then
  update public.wallets set diamonds=diamonds+(v_diamonds*p_quantity),updated_at=now() where user_id=p_receiver_id;
  insert into public.wallet_transactions(user_id,type,amount,description,reference_id,currency,status)
  values(p_receiver_id,'credit',v_diamonds*p_quantity,'Diamantes recebidos por presente',v_transfer::text,'diamonds','completed');
 end if;
 insert into public.notifications(user_id,actor_id,kind,entity_id,title,body)
 values(p_receiver_id,v_user,'gift',v_transfer,
 case when v_self_gift then 'Presente adicionado à sua mochila' else 'Você recebeu um presente' end,
 case when v_self_gift then 'Sua compra foi adicionada ao inventário.' else 'Um presente chegou à sua mochila.' end);
 return v_transfer;
end; $$;
revoke all on function public.send_virtual_gift(uuid,uuid,integer) from public,anon;
grant execute on function public.send_virtual_gift(uuid,uuid,integer) to authenticated;