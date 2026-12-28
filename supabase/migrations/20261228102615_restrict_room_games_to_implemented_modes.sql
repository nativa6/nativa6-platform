CREATE OR REPLACE FUNCTION public.create_room_game(p_room_id uuid, p_game_type text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_game_id uuid;
  v_state jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'É necessário entrar na conta.';
  END IF;

  -- Only expose game modes that have complete rules and a working client.
  IF p_game_type IS DISTINCT FROM 'tic_tac_toe' THEN
    RAISE EXCEPTION 'Este jogo ainda não está disponível.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.room_members
    WHERE room_id = p_room_id
      AND user_id = v_uid
      AND left_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Entre na sala antes de criar uma partida.';
  END IF;

  v_state := jsonb_build_object(
    'board', jsonb_build_array(NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),
    'next_user', v_uid,
    'winner', NULL,
    'draw', false
  );

  INSERT INTO public.room_games(room_id, game_type, host_id, max_players, state)
  VALUES (p_room_id, 'tic_tac_toe', v_uid, 2, v_state)
  RETURNING id INTO v_game_id;

  INSERT INTO public.room_game_players(game_id, user_id, seat)
  VALUES (v_game_id, v_uid, 1);

  RETURN v_game_id;
END;
$function$;
