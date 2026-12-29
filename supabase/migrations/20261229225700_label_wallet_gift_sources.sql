alter table public.wallet_transactions add column if not exists source_type text;
alter table public.wallet_transactions add column if not exists source_id uuid;

create or replace function public.send_virtual_gift(p_receiver_id uuid,p_gift_id uuid,p_quantity integer default 1)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_price bigint; v_diamonds bigint; v_transfer uuid; v_total bigint; v_self_gift boolean;
begin
 if v_user is null or p_receiver_id is null or p_quantity not between 1 and 100 then raise exception 'Invalid gift transfer'; end if;
 if not exists(select 1 from public.profiles where id=v_user and is_active=true) then raise exception 'Conta suspensa.'; end if;
 v_self_gift:=p_receiver_id=v_user;
 select coin_price,diamond_reward into v_price,v_diamonds from public.gift_catalog where id=p_gift_id and is_active=true;
 if v_price is null or v_price<=0 then raise exception 'Gift unavailable'; end if;
 v_total:=v_price*p_quantity;
 insert into public.gift_transfers(sender_id,receiver_id,gift_id,quantity,total_coins)
 values(v_user,p_receiver_id,p_gift_id,p_quantity,v_total) returning id into v_transfer;
 update public.wallets set balance=balance-v_total,updated_at=now() where user_id=v_user and balance>=v_total;
 if not found then raise exception 'Insufficient coin balance'; end if;
 insert into public.wallet_transactions(user_id,type,amount,description,reference_id,currency,status,source_type,source_id)
 values(v_user,'debit',v_total,case when v_self_gift then 'Presente comprado para a própria mochila' else 'Envio de presente' end,v_transfer::text,'coins','completed',case when v_self_gift then 'inventory_gift' else 'private_gift_purchase' end,p_receiver_id);
 insert into public.user_inventory(user_id,gift_id,quantity) values(p_receiver_id,p_gift_id,p_quantity)
 on conflict(user_id,gift_id) do update set quantity=public.user_inventory.quantity+excluded.quantity,updated_at=now();
 if not v_self_gift and v_diamonds>0 then
  update public.wallets set diamonds=diamonds+(v_diamonds*p_quantity),updated_at=now() where user_id=p_receiver_id;
  insert into public.wallet_transactions(user_id,type,amount,description,reference_id,currency,status,source_type,source_id)
  values(p_receiver_id,'credit',v_diamonds*p_quantity,'Diamantes recebidos por presente',v_transfer::text,'diamonds','completed','private_gift',v_user);
 end if;
 insert into public.notifications(user_id,actor_id,kind,entity_id,title,body)
 values(p_receiver_id,v_user,'gift',v_transfer,
 case when v_self_gift then 'Presente adicionado à sua mochila' else 'Você recebeu um presente' end,
 case when v_self_gift then 'Sua compra foi adicionada ao inventário.' else 'Um presente chegou à sua mochila.' end);
 return v_transfer;
end; $$;
revoke all on function public.send_virtual_gift(uuid,uuid,integer) from public,anon;
grant execute on function public.send_virtual_gift(uuid,uuid,integer) to authenticated;

create or replace function public.send_room_gift(p_room_id uuid,p_receiver_id uuid,p_gift_id uuid,p_quantity integer default 1)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_transfer uuid; v_total bigint;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if p_receiver_id=v_user then raise exception 'Use a opção de comprar presente para sua própria mochila.'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_user and left_at is null) then raise exception 'Entre na sala antes de enviar um presente'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=p_receiver_id and left_at is null) then raise exception 'O destinatário precisa estar na sala'; end if;
 v_transfer:=public.send_virtual_gift(p_receiver_id,p_gift_id,p_quantity);
 select total_coins into v_total from public.gift_transfers where id=v_transfer;
 update public.wallet_transactions set source_type='room_gift_purchase',source_id=p_room_id where reference_id=v_transfer::text and user_id=v_user and currency='coins' and type='debit';
 update public.wallet_transactions set source_type='room_gift',source_id=p_room_id where reference_id=v_transfer::text and user_id=p_receiver_id and currency='diamonds' and type='credit';
 insert into public.room_contributions(room_id,user_id,contributed_coins,updated_at)
 values(p_room_id,v_user,v_total,now())
 on conflict(room_id,user_id) do update set contributed_coins=public.room_contributions.contributed_coins+excluded.contributed_coins,updated_at=now();
 return v_transfer;
end; $$;
revoke all on function public.send_room_gift(uuid,uuid,uuid,integer) from public,anon;
grant execute on function public.send_room_gift(uuid,uuid,uuid,integer) to authenticated;