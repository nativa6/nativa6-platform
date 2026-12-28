CREATE OR REPLACE FUNCTION private.touch_conversation_last_message()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL OR auth.uid() <> NEW.sender_id THEN
    RAISE EXCEPTION 'Invalid message sender';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.conversation_members cm
    WHERE cm.conversation_id = NEW.conversation_id
      AND cm.user_id = NEW.sender_id
  ) THEN
    RAISE EXCEPTION 'Conversation membership required';
  END IF;

  UPDATE public.conversations
  SET last_message_at = NEW.created_at
  WHERE id = NEW.conversation_id;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.touch_conversation_last_message() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS conversation_messages_touch_last_message
  ON public.conversation_messages;

CREATE TRIGGER conversation_messages_touch_last_message
AFTER INSERT ON public.conversation_messages
FOR EACH ROW
EXECUTE FUNCTION private.touch_conversation_last_message();

ALTER PUBLICATION supabase_realtime
  ADD TABLE public.conversation_messages;
