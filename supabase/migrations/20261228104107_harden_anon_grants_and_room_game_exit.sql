-- Remove unnecessary unauthenticated table and sequence privileges.
-- Nativa6 requires an authenticated Supabase session for app data access.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM anon;

-- Keep privileged game RPCs isolated from caller-controlled search_path.
ALTER FUNCTION public.create_room_game(uuid, text) SET search_path = '';
ALTER FUNCTION public.join_room_game(uuid) SET search_path = '';
ALTER FUNCTION public.play_tic_tac_toe(uuid, integer) SET search_path = '';
ALTER FUNCTION public.leave_room_game(uuid) SET search_path = '';

-- A caller must actually be a participant before leaving/abandoning a game.
CREATE OR REPLACE FUNCTION public.leave_room_game(p_game_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_host uuid;
  v_status text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'É necessário entrar na conta.';
  END IF;

  SELECT host_id, status
    INTO v_host, v_status
  FROM public.room_games
  WHERE id = p_game_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Partida não encontrada.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.room_game_players
    WHERE game_id = p_game_id
      AND user_id = v_uid
  ) THEN
    RAISE EXCEPTION 'Você não participa desta partida.';
  END IF;

  DELETE FROM public.room_game_players
  WHERE game_id = p_game_id
    AND user_id = v_uid;

  IF v_host = v_uid OR v_status = 'in_progress' THEN
    UPDATE public.room_games
    SET status = 'abandoned',
        updated_at = now()
    WHERE id = p_game_id
      AND status <> 'completed';
  END IF;
END;
$function$;

-- Future tables created by the project owner should not be reachable by anon.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM anon;
