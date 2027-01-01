GRANT SELECT ON TABLE public.rooms TO authenticated;

CREATE OR REPLACE FUNCTION private.touch_room_activity_from_message()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.room_id IS NOT NULL THEN
    IF NEW.sender_id IS DISTINCT FROM (SELECT auth.uid()) THEN
      RAISE EXCEPTION 'Remetente não autorizado.'
        USING ERRCODE = '42501';
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM public.room_members AS rm
      WHERE rm.room_id = NEW.room_id
        AND rm.user_id = NEW.sender_id
        AND rm.left_at IS NULL
        AND rm.is_silenced = false
    ) THEN
      RAISE EXCEPTION 'Participante não autorizado na sala.'
        USING ERRCODE = '42501';
    END IF;

    UPDATE public.rooms
    SET last_activity_at =
          GREATEST(COALESCE(last_activity_at, NEW.created_at), NEW.created_at),
        is_live = true
    WHERE id = NEW.room_id
      AND room_kind = 'personal';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE EXECUTE
ON FUNCTION private.touch_room_activity_from_message()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS messages_touch_room_activity
ON public.messages;

CREATE TRIGGER messages_touch_room_activity
AFTER INSERT ON public.messages
FOR EACH ROW
EXECUTE FUNCTION private.touch_room_activity_from_message();
