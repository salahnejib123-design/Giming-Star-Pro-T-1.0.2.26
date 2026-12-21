-- 0023: written and voice chat in every online match (friends and random opponents)
-- Run once in the Supabase SQL editor. Safe to run again.

CREATE OR REPLACE FUNCTION send_chat(p_match_id uuid, p_kind text, p_body text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid; v_gap interval;
BEGIN
  IF p_kind NOT IN ('t','v') OR p_body IS NULL OR length(p_body) = 0 THEN RETURN false; END IF;
  IF p_kind = 't' THEN
    IF length(p_body) > 60 OR p_body ~* '(https?:|www\.|\.com|\.net|\.org|\.me|[0-9]{7,})' THEN RETURN false; END IF;
    v_gap := interval '2 seconds';
  ELSE
    IF length(p_body) > 90000 OR p_body NOT LIKE 'data:audio/%' THEN RETURN false; END IF;
    v_gap := interval '8 seconds';
  END IF;
  SELECT * INTO m FROM matches WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN false; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  PERFORM 1 FROM match_chat WHERE sender = v_uid AND kind = p_kind AND created_at > now() - v_gap;
  IF FOUND THEN RETURN false; END IF;
  DELETE FROM match_chat WHERE created_at < now() - interval '1 hour';
  INSERT INTO match_chat (match_id, sender, kind, body) VALUES (p_match_id, v_uid, p_kind, p_body);
  RETURN true;
END $$;

REVOKE EXECUTE ON FUNCTION send_chat(uuid, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION send_chat(uuid, text, text) TO ludo_app;
