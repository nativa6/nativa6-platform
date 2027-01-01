CREATE OR REPLACE FUNCTION public.list_my_message_conversations(
  p_filter text DEFAULT 'all',
  p_search text DEFAULT NULL,
  p_limit integer DEFAULT 100,
  p_offset integer DEFAULT 0
)
RETURNS TABLE (
  conversation_id uuid,
  is_group boolean,
  title text,
  last_message_at timestamptz,
  last_message_content text,
  last_message_sender_id uuid,
  unread_count bigint,
  profile jsonb
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_filter text := lower(btrim(coalesce(p_filter, 'all')));
  v_search text := nullif(left(btrim(coalesce(p_search, '')), 100), '');
  v_limit integer := least(greatest(coalesce(p_limit, 100), 1), 100);
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Autenticação necessária.';
  END IF;
  IF v_filter NOT IN ('all', 'unread', 'unanswered', 'groups', 'direct') THEN
    RAISE EXCEPTION 'Filtro de mensagens inválido.';
  END IF;

  RETURN QUERY
  SELECT
    c.id, c.is_group, c.title, c.last_message_at,
    latest.content, latest.sender_id,
    coalesce(unread.total, 0)::bigint,
    CASE
      WHEN c.is_group THEN jsonb_build_object(
        'display_name', coalesce(c.title, 'Grupo'),
        'username', NULL,
        'avatar_url', NULL
      )
      ELSE coalesce(
        peer.profile,
        jsonb_build_object(
          'display_name', 'Usuário',
          'username', NULL,
          'avatar_url', NULL
        )
      )
    END
  FROM public.conversation_members AS mine
  JOIN public.conversations AS c ON c.id = mine.conversation_id
  LEFT JOIN LATERAL (
    SELECT m.content, m.sender_id
    FROM public.conversation_messages AS m
    WHERE m.conversation_id = c.id AND m.deleted_at IS NULL
    ORDER BY m.created_at DESC, m.id DESC
    LIMIT 1
  ) AS latest ON true
  LEFT JOIN LATERAL (
    SELECT count(*)::bigint AS total
    FROM public.conversation_messages AS m
    WHERE m.conversation_id = c.id
      AND m.deleted_at IS NULL
      AND m.sender_id <> v_user_id
      AND m.created_at > coalesce(mine.last_read_at, mine.joined_at)
  ) AS unread ON true
  LEFT JOIN LATERAL (
    SELECT jsonb_build_object(
      'public_id', p.public_id,
      'username', p.username,
      'display_name', p.display_name,
      'avatar_url', p.avatar_url
    ) AS profile
    FROM public.conversation_members AS other_member
    JOIN public.profiles AS p ON p.id = other_member.user_id
    WHERE other_member.conversation_id = c.id
      AND other_member.user_id <> v_user_id
      AND NOT c.is_group
      AND private.can_view_profile(p.id)
    ORDER BY other_member.joined_at
    LIMIT 1
  ) AS peer ON true
  WHERE mine.user_id = v_user_id
    AND (
      v_filter = 'all'
      OR (v_filter = 'unread' AND coalesce(unread.total, 0) > 0)
      OR (v_filter = 'unanswered' AND latest.sender_id = v_user_id)
      OR (v_filter = 'groups' AND c.is_group = true)
      OR (v_filter = 'direct' AND c.is_group = false)
    )
    AND (
      v_search IS NULL
      OR coalesce(c.title, '') ILIKE '%' || v_search || '%'
      OR coalesce(peer.profile->>'username', '') ILIKE '%' || v_search || '%'
      OR coalesce(peer.profile->>'display_name', '') ILIKE '%' || v_search || '%'
      OR coalesce(latest.content, '') ILIKE '%' || v_search || '%'
    )
  ORDER BY c.last_message_at DESC, c.id DESC
  LIMIT v_limit OFFSET v_offset;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mark_conversation_read(p_conversation_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Autenticação necessária.';
  END IF;
  UPDATE public.conversation_members
  SET last_read_at = now()
  WHERE conversation_id = p_conversation_id AND user_id = v_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Participação na conversa não encontrada.';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.list_my_message_conversations(text, text, integer, integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.mark_conversation_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_my_message_conversations(text, text, integer, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mark_conversation_read(uuid) TO authenticated;
