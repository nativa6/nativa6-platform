-- Personal voice rooms: server-side presence, one-minute idle expiration and safe reopening.
ALTER TABLE public.rooms
  ADD COLUMN IF NOT EXISTS last_activity_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE public.room_members
  ADD COLUMN IF NOT EXISTS last_seen_at timestamptz NOT NULL DEFAULT now();

CREATE OR REPLACE FUNCTION public.touch_room_activity_from_member()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_activity_at timestamptz := now();
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.left_at IS DISTINCT FROM OLD.left_at AND NEW.left_at IS NOT NULL THEN
      v_activity_at := NEW.left_at;
    ELSIF NEW.left_at IS NOT DISTINCT FROM OLD.left_at
      AND NEW.seat_number IS NOT DISTINCT FROM OLD.seat_number
      AND NEW.mic_muted IS NOT DISTINCT FROM OLD.mic_muted
      AND NEW.is_silenced IS NOT DISTINCT FROM OLD.is_silenced
      AND NEW.role IS NOT DISTINCT FROM OLD.role THEN
      RETURN NEW;
    END IF;
  END IF;

  UPDATE public.rooms
  SET last_activity_at = GREATEST(COALESCE(last_activity_at, v_activity_at), v_activity_at),
      is_live = CASE WHEN NEW.left_at IS NULL THEN true ELSE is_live END
  WHERE id = NEW.room_id AND room_kind = 'personal';
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS room_members_touch_room_activity ON public.room_members;
CREATE TRIGGER room_members_touch_room_activity
AFTER INSERT OR UPDATE OF left_at, seat_number, mic_muted, is_silenced, role
ON public.room_members
FOR EACH ROW EXECUTE FUNCTION public.touch_room_activity_from_member();

CREATE OR REPLACE FUNCTION public.touch_room_activity_from_message()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NEW.room_id IS NOT NULL THEN
    UPDATE public.rooms
    SET last_activity_at = GREATEST(COALESCE(last_activity_at, NEW.created_at), NEW.created_at),
        is_live = true
    WHERE id = NEW.room_id AND room_kind = 'personal';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS messages_touch_room_activity ON public.messages;
CREATE TRIGGER messages_touch_room_activity
AFTER INSERT ON public.messages
FOR EACH ROW EXECUTE FUNCTION public.touch_room_activity_from_message();

CREATE OR REPLACE FUNCTION public.touch_room_activity_from_contribution()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  UPDATE public.rooms
  SET last_activity_at = now()
  WHERE id = NEW.room_id AND room_kind = 'personal';
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS room_contributions_touch_room_activity ON public.room_contributions;
CREATE TRIGGER room_contributions_touch_room_activity
AFTER INSERT OR UPDATE ON public.room_contributions
FOR EACH ROW EXECUTE FUNCTION public.touch_room_activity_from_contribution();

CREATE OR REPLACE FUNCTION public.heartbeat_voice_room(p_room_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  UPDATE public.room_members
  SET last_seen_at = now()
  WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'You are not an active member of this room'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.join_voice_room(p_room_id uuid, p_password text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_owner uuid;
  v_locked boolean;
  v_hash text;
  v_live boolean;
  v_kind text;
  v_admin boolean := false;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  SELECT owner_id, is_locked, password_hash, is_live, room_kind
  INTO v_owner, v_locked, v_hash, v_live, v_kind
  FROM public.rooms
  WHERE id = p_room_id AND is_archived = false
  FOR UPDATE;

  IF v_owner IS NULL THEN RAISE EXCEPTION 'Room not found'; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = v_user AND role = 'admin'::public.user_role
  ) INTO v_admin;

  IF v_kind = 'personal' AND v_live = false AND v_owner <> v_user AND NOT v_admin THEN
    RAISE EXCEPTION 'This personal room is closed';
  END IF;

  IF v_locked AND v_owner <> v_user AND NOT v_admin THEN
    IF p_password IS NULL OR v_hash IS NULL
      OR extensions.crypt(p_password, v_hash) <> v_hash THEN
      RAISE EXCEPTION 'Senha da sala incorreta';
    END IF;
  END IF;

  INSERT INTO public.room_members(room_id, user_id, role, joined_at, left_at, last_seen_at)
  VALUES (
    p_room_id,
    v_user,
    CASE WHEN v_owner = v_user THEN 'host'::public.room_role ELSE 'member'::public.room_role END,
    now(), NULL, now()
  )
  ON CONFLICT (room_id, user_id) DO UPDATE
  SET joined_at = now(),
      left_at = NULL,
      last_seen_at = now(),
      seat_number = NULL,
      mic_muted = true;

  INSERT INTO public.room_visit_sessions(room_id, user_id)
  SELECT p_room_id, v_user
  WHERE NOT EXISTS (
    SELECT 1 FROM public.room_visit_sessions
    WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL
  );

  UPDATE public.rooms
  SET is_live = true, last_activity_at = now()
  WHERE id = p_room_id AND room_kind = 'personal';
END;
$$;

CREATE OR REPLACE FUNCTION public.leave_voice_room(p_room_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  UPDATE public.room_visit_sessions
  SET left_at = now()
  WHERE room_id = p_room_id AND user_id = v_user AND left_at IS NULL;
  UPDATE public.room_members
  SET left_at = now(), seat_number = NULL, mic_muted = true, last_seen_at = now()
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
  UPDATE public.room_members m
  SET left_at = m.last_seen_at, seat_number = NULL, mic_muted = true
  FROM public.rooms r
  WHERE r.id = m.room_id AND r.room_kind = 'personal'
    AND m.left_at IS NULL AND m.last_seen_at < now() - interval '45 seconds';

  UPDATE public.rooms r
  SET is_live = false
  WHERE r.room_kind = 'personal' AND r.is_archived = false AND r.is_live = true
    AND r.last_activity_at <= now() - interval '1 minute'
    AND NOT EXISTS (
      SELECT 1 FROM public.room_members m
      WHERE m.room_id = r.id AND m.left_at IS NULL
        AND m.last_seen_at >= now() - interval '45 seconds'
    );

  GET DIAGNOSTICS v_closed = ROW_COUNT;
  RETURN v_closed;
END;
$$;

REVOKE ALL ON FUNCTION public.heartbeat_voice_room(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.heartbeat_voice_room(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.expire_idle_personal_rooms() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.expire_idle_personal_rooms() TO postgres;

CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
GRANT USAGE ON SCHEMA cron TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA cron TO postgres;

DO $$
DECLARE v_job_id bigint;
BEGIN
  FOR v_job_id IN SELECT jobid FROM cron.job WHERE jobname = 'nativa6-expire-idle-personal-rooms'
  LOOP
    PERFORM cron.unschedule(v_job_id);
  END LOOP;
  PERFORM cron.schedule(
    'nativa6-expire-idle-personal-rooms',
    '*/10 * * * * *',
    'SELECT public.expire_idle_personal_rooms();'
  );
END;
$$;
