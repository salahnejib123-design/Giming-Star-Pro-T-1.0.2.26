-- 0021: written and voice messages between friends during an online match, with report support.
CREATE TABLE IF NOT EXISTS match_chat (
  id         bigserial PRIMARY KEY,
  match_id   uuid NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  sender     uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  kind       text NOT NULL CHECK (kind IN ('t','v')),
  body       text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS match_chat_match_idx ON match_chat (match_id, id);

CREATE TABLE IF NOT EXISTS chat_reports (
  id         bigserial PRIMARY KEY,
  match_id   uuid NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  reporter   uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  reported   uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  evidence   text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON match_chat, chat_reports FROM PUBLIC, ludo_app;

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
  IF NOT are_friends(v_uid, v_opp) THEN RETURN false; END IF;
  PERFORM 1 FROM match_chat WHERE sender = v_uid AND kind = p_kind AND created_at > now() - v_gap;
  IF FOUND THEN RETURN false; END IF;
  DELETE FROM match_chat WHERE created_at < now() - interval '1 hour';
  INSERT INTO match_chat (match_id, sender, kind, body) VALUES (p_match_id, v_uid, p_kind, p_body);
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION get_chat(p_match_id uuid, p_after bigint) RETURNS TABLE (id bigint, kind text, body text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid();
BEGIN
  RETURN QUERY
  SELECT c.id, c.kind, c.body FROM match_chat c
  JOIN matches m ON m.id = c.match_id AND v_uid IN (m.player_white, m.player_black)
  WHERE c.match_id = p_match_id AND c.sender <> v_uid AND c.id > COALESCE(p_after, 0)
    AND c.created_at > now() - interval '15 seconds'
  ORDER BY c.id;
END $$;

-- the reporter sends the opponent's last messages to the game owner (text only; voice is noted)
CREATE OR REPLACE FUNCTION report_chat(p_match_id uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid; v_ev text;
BEGIN
  SELECT * INTO m FROM matches WHERE id = p_match_id AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN false; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  SELECT string_agg(CASE WHEN kind = 't' THEN body ELSE '[voice message]' END, E'\n' ORDER BY id) INTO v_ev
  FROM (SELECT * FROM match_chat WHERE match_id = p_match_id AND sender = v_opp ORDER BY id DESC LIMIT 5) x;
  INSERT INTO chat_reports (match_id, reporter, reported, evidence) VALUES (p_match_id, v_uid, v_opp, COALESCE(v_ev, ''));
  RETURN true;
END $$;

REVOKE EXECUTE ON FUNCTION send_chat(uuid, text, text), get_chat(uuid, bigint), report_chat(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION send_chat(uuid, text, text), get_chat(uuid, bigint), report_chat(uuid) TO ludo_app;
