-- room_visit_sessions.duration_seconds is generated from joined_at/left_at; update only left_at.
CREATE OR REPLACE FUNCTION public.leave_voice_room(p_room_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  UPDATE public.room_visit_sessions
  SET left_at = now()
  WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL;

  UPDATE public.room_members
  SET left_at = now(),
      seat_number = NULL,
      mic_muted = true,
      last_seen_at = now()
  WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.expire_idle_personal_rooms()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_closed integer := 0;
BEGIN
  UPDATE public.room_visit_sessions s
  SET left_at = m.last_seen_at
  FROM public.room_members m
  JOIN public.rooms r ON r.id = m.room_id
  WHERE s.room_id = m.room_id
    AND s.user_id = m.user_id
    AND s.left_at IS NULL
    AND m.left_at IS NULL
    AND r.room_kind = 'personal'
    AND m.last_seen_at < now() - interval '45 seconds';

  UPDATE public.room_members m
  SET left_at = m.last_seen_at,
      seat_number = NULL,
      mic_muted = true
  FROM public.rooms r
  WHERE r.id = m.room_id
    AND r.room_kind = 'personal'
    AND m.left_at IS NULL
    AND m.last_seen_at < now() - interval '45 seconds';

  UPDATE public.rooms r
  SET is_live = false
  WHERE r.room_kind = 'personal'
    AND r.is_archived = false
    AND r.is_live = true
    AND r.last_activity_at <= now() - interval '1 minute'
    AND NOT EXISTS (
      SELECT 1
      FROM public.room_members m
      WHERE m.room_id = r.id
        AND m.left_at IS NULL
        AND m.last_seen_at >= now() - interval '45 seconds'
    );

  GET DIAGNOSTICS v_closed = ROW_COUNT;
  RETURN v_closed;
END;
$$;

SELECT cron.alter_job(
  job_id := (SELECT jobid FROM cron.job WHERE jobname = 'nativa6-expire-idle-personal-rooms'),
  schedule := '10 seconds'
);
