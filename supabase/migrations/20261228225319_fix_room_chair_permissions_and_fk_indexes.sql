-- Correct room-chair authorization when the caller has no room role.
-- Lock the room row so chair-count changes are serialized.
CREATE OR REPLACE FUNCTION public.set_room_chair_count(p_room_id uuid, p_count integer)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_owner uuid;
  v_role public.room_role;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_count IS NULL OR p_count < 2 OR p_count > 30 THEN
    RAISE EXCEPTION 'A sala deve ter de 2 a 30 cadeiras';
  END IF;

  SELECT owner_id
    INTO v_owner
  FROM public.rooms
  WHERE id = p_room_id
    AND is_archived = false
  FOR UPDATE;

  IF v_owner IS NULL THEN
    RAISE EXCEPTION 'Sala não encontrada';
  END IF;

  SELECT role
    INTO v_role
  FROM public.room_members
  WHERE room_id = p_room_id
    AND user_id = auth.uid()
    AND left_at IS NULL;

  IF auth.uid() <> v_owner
     AND COALESCE(v_role::text, '') <> 'moderator' THEN
    RAISE EXCEPTION 'Somente o dono ou um ADM pode alterar as cadeiras';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.room_members
    WHERE room_id = p_room_id
      AND left_at IS NULL
      AND seat_number > p_count
  ) THEN
    RAISE EXCEPTION 'Há pessoas ocupando cadeiras acima desse limite';
  END IF;

  UPDATE public.rooms
  SET chair_count = p_count,
      locked_seats = ARRAY(
        SELECT x
        FROM unnest(COALESCE(locked_seats, '{}'::integer[])) AS x
        WHERE x <= p_count
      )
  WHERE id = p_room_id;
END;
$function$;

-- Cover the reverse lookup sides of these foreign keys.
CREATE INDEX IF NOT EXISTS room_followers_user_id_idx
  ON public.room_followers (user_id);

CREATE INDEX IF NOT EXISTS user_equipped_cosmetics_cosmetic_id_idx
  ON public.user_equipped_cosmetics (cosmetic_id);
