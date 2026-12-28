ALTER TABLE public.gift_transfers
  DROP CONSTRAINT IF EXISTS gift_transfer_not_self;

CREATE OR REPLACE FUNCTION public.send_virtual_gift(
  p_receiver_id uuid,
  p_gift_id uuid,
  p_quantity integer DEFAULT 1
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_price bigint;
  v_diamonds bigint;
  v_transfer uuid;
  v_total bigint;
  v_self_gift boolean;
BEGIN
  IF v_user IS NULL
     OR p_receiver_id IS NULL
     OR p_quantity NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'Invalid gift transfer';
  END IF;

  v_self_gift := p_receiver_id = v_user;

  SELECT coin_price, diamond_reward
    INTO v_price, v_diamonds
  FROM public.gift_catalog
  WHERE id = p_gift_id
    AND is_active = true;

  IF v_price IS NULL OR v_price <= 0 THEN
    RAISE EXCEPTION 'Gift unavailable';
  END IF;

  v_total := v_price * p_quantity;

  UPDATE public.wallets
  SET balance = balance - v_total,
      updated_at = now()
  WHERE user_id = v_user
    AND balance >= v_total;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Insufficient coin balance';
  END IF;

  INSERT INTO public.wallet_transactions(
    user_id, type, amount, description, currency, status
  )
  VALUES (
    v_user, 'debit', v_total,
    CASE WHEN v_self_gift
      THEN 'Presente comprado para a própria mochila'
      ELSE 'Envio de presente'
    END,
    'coins', 'completed'
  );

  INSERT INTO public.gift_transfers(
    sender_id, receiver_id, gift_id, quantity, total_coins
  )
  VALUES (v_user, p_receiver_id, p_gift_id, p_quantity, v_total)
  RETURNING id INTO v_transfer;

  INSERT INTO public.user_inventory(user_id, gift_id, quantity)
  VALUES (p_receiver_id, p_gift_id, p_quantity)
  ON CONFLICT (user_id, gift_id)
  DO UPDATE SET
    quantity = public.user_inventory.quantity + EXCLUDED.quantity,
    updated_at = now();

  -- Self-purchases do not award diamonds, preventing a coin-to-diamond loop.
  IF NOT v_self_gift AND v_diamonds > 0 THEN
    UPDATE public.wallets
    SET diamonds = diamonds + (v_diamonds * p_quantity),
        updated_at = now()
    WHERE user_id = p_receiver_id;

    INSERT INTO public.wallet_transactions(
      user_id, type, amount, description, currency, status
    )
    VALUES (
      p_receiver_id, 'credit', v_diamonds * p_quantity,
      'Diamantes recebidos por presente', 'diamonds', 'completed'
    );
  END IF;

  INSERT INTO public.notifications(
    user_id, actor_id, kind, entity_id, title, body
  )
  VALUES (
    p_receiver_id, v_user, 'gift', v_transfer,
    CASE WHEN v_self_gift THEN 'Presente adicionado à sua mochila'
         ELSE 'Você recebeu um presente' END,
    CASE WHEN v_self_gift THEN 'Sua compra foi adicionada ao inventário.'
         ELSE 'Um presente chegou à sua mochila.' END
  );

  RETURN v_transfer;
END;
$function$;

CREATE OR REPLACE FUNCTION public.send_room_gift(
  p_room_id uuid,
  p_receiver_id uuid,
  p_gift_id uuid,
  p_quantity integer DEFAULT 1
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_transfer uuid;
  v_total bigint;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_receiver_id = v_user THEN
    RAISE EXCEPTION 'Use a opção de comprar presente para sua própria mochila.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.room_members
    WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Entre na sala antes de enviar um presente';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.room_members
    WHERE room_id = p_room_id AND user_id = p_receiver_id AND left_at IS NULL
  ) THEN
    RAISE EXCEPTION 'O destinatário precisa estar na sala';
  END IF;

  v_transfer := public.send_virtual_gift(p_receiver_id, p_gift_id, p_quantity);

  SELECT total_coins INTO v_total
  FROM public.gift_transfers WHERE id = v_transfer;

  INSERT INTO public.room_contributions(
    room_id, user_id, contributed_coins, updated_at
  )
  VALUES (p_room_id, v_user, v_total, now())
  ON CONFLICT (room_id, user_id)
  DO UPDATE SET
    contributed_coins = public.room_contributions.contributed_coins + EXCLUDED.contributed_coins,
    updated_at = now();

  RETURN v_transfer;
END;
$function$;
