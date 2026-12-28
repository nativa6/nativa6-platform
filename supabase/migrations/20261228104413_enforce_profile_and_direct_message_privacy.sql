CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA private
  REVOKE ALL ON FUNCTIONS FROM PUBLIC;

CREATE OR REPLACE FUNCTION private.can_view_profile(p_target_user uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND (
      p_target_user = auth.uid()
      OR COALESCE(
        (SELECT s.profile_visibility FROM public.user_settings s WHERE s.user_id = p_target_user),
        'public'
      ) = 'public'
      OR (
        COALESCE(
          (SELECT s.profile_visibility FROM public.user_settings s WHERE s.user_id = p_target_user),
          'public'
        ) = 'friends'
        AND EXISTS (
          SELECT 1 FROM public.friendships f
          WHERE f.user_id = auth.uid() AND f.friend_id = p_target_user
        )
      )
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_send_direct_message(
  p_conversation_id uuid,
  p_sender_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_member_count integer;
  v_receiver_id uuid;
  v_allow_messages text;
BEGIN
  IF auth.uid() IS NULL OR p_sender_id <> auth.uid() THEN
    RETURN false;
  END IF;

  SELECT count(*)::integer INTO v_member_count
  FROM public.conversation_members
  WHERE conversation_id = p_conversation_id;

  IF v_member_count <> 2 THEN
    RETURN true;
  END IF;

  SELECT user_id INTO v_receiver_id
  FROM public.conversation_members
  WHERE conversation_id = p_conversation_id AND user_id <> p_sender_id
  LIMIT 1;

  IF v_receiver_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT allow_messages INTO v_allow_messages
  FROM public.user_settings
  WHERE user_id = v_receiver_id;

  v_allow_messages := COALESCE(v_allow_messages, 'everyone');

  IF v_allow_messages = 'nobody' THEN
    RETURN false;
  END IF;

  IF v_allow_messages = 'friends' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.friendships f
      WHERE f.user_id = p_sender_id AND f.friend_id = v_receiver_id
    );
  END IF;

  RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION private.can_view_profile(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.can_send_direct_message(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.can_view_profile(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_send_direct_message(uuid, uuid) TO authenticated;

DROP POLICY IF EXISTS "profiles readable" ON public.profiles;
CREATE POLICY "profiles readable" ON public.profiles
FOR SELECT TO authenticated
USING ((SELECT private.can_view_profile(id)));

DROP POLICY IF EXISTS "members send conversation messages" ON public.conversation_messages;
CREATE POLICY "members send conversation messages" ON public.conversation_messages
FOR INSERT TO authenticated
WITH CHECK (
  sender_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.conversation_members cm
    WHERE cm.conversation_id = conversation_messages.conversation_id
      AND cm.user_id = (SELECT auth.uid())
  )
  AND (SELECT private.can_send_direct_message(
    conversation_messages.conversation_id,
    conversation_messages.sender_id
  ))
);

CREATE OR REPLACE FUNCTION public.request_friend(p_receiver_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
  v_allow_requests boolean;
BEGIN
  IF auth.uid() IS NULL OR p_receiver_id IS NULL OR p_receiver_id = auth.uid() THEN
    RAISE EXCEPTION 'Invalid friend request';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = p_receiver_id AND is_active = true
  ) THEN
    RAISE EXCEPTION 'User unavailable';
  END IF;

  IF NOT private.can_view_profile(p_receiver_id) THEN
    RAISE EXCEPTION 'Este perfil não está disponível para você.';
  END IF;

  SELECT allow_friend_requests INTO v_allow_requests
  FROM public.user_settings WHERE user_id = p_receiver_id;

  IF COALESCE(v_allow_requests, true) = false THEN
    RAISE EXCEPTION 'Este usuário não aceita solicitações de amizade.';
  END IF;

  INSERT INTO public.friend_requests(sender_id, receiver_id)
  VALUES (auth.uid(), p_receiver_id)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    RAISE EXCEPTION 'A pending request already exists';
  END IF;

  INSERT INTO public.notifications(user_id, actor_id, kind, title, body)
  VALUES (p_receiver_id, auth.uid(), 'friend_request',
    'Nova solicitação de amizade', 'Alguém quer adicionar você.');

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.open_direct_conversation(p_other_user uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
  v_allow_messages text;
BEGIN
  IF auth.uid() IS NULL OR p_other_user IS NULL OR p_other_user = auth.uid() THEN
    RAISE EXCEPTION 'Invalid conversation';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = p_other_user AND is_active = true
  ) THEN
    RAISE EXCEPTION 'User unavailable';
  END IF;

  IF NOT private.can_view_profile(p_other_user) THEN
    RAISE EXCEPTION 'Este perfil não está disponível para você.';
  END IF;

  SELECT allow_messages INTO v_allow_messages
  FROM public.user_settings WHERE user_id = p_other_user;
  v_allow_messages := COALESCE(v_allow_messages, 'everyone');

  IF v_allow_messages = 'nobody' THEN
    RAISE EXCEPTION 'Este usuário não aceita mensagens.';
  END IF;

  IF v_allow_messages = 'friends'
     AND NOT EXISTS (
       SELECT 1 FROM public.friendships
       WHERE user_id = auth.uid() AND friend_id = p_other_user
     ) THEN
    RAISE EXCEPTION 'Este usuário aceita mensagens apenas de amigos.';
  END IF;

  SELECT c.id INTO v_id
  FROM public.conversations c
  WHERE c.is_group = false
    AND EXISTS (
      SELECT 1 FROM public.conversation_members a
      WHERE a.conversation_id = c.id AND a.user_id = auth.uid()
    )
    AND EXISTS (
      SELECT 1 FROM public.conversation_members b
      WHERE b.conversation_id = c.id AND b.user_id = p_other_user
    )
    AND (SELECT count(*) FROM public.conversation_members z
         WHERE z.conversation_id = c.id) = 2
  LIMIT 1;

  IF v_id IS NULL THEN
    INSERT INTO public.conversations(created_by)
    VALUES (auth.uid())
    RETURNING id INTO v_id;
    INSERT INTO public.conversation_members(conversation_id, user_id)
    VALUES (v_id, auth.uid()), (v_id, p_other_user);
  END IF;

  RETURN v_id;
END;
$function$;
