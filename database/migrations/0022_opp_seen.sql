-- 0022: presence inside a match. Each player shows a sign of life only while he is on the match screen,
-- so the other player sees "the opponent is offline" if he leaves the screen or loses the connection,
-- and the match goes to the one who stayed after about a minute.
CREATE TABLE IF NOT EXISTS match_presence (
  match_id uuid NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  user_id  uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  seen_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (match_id, user_id)
);
REVOKE ALL ON match_presence FROM PUBLIC, ludo_app;

CREATE OR REPLACE FUNCTION match_ping(p_match_id uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid();
BEGIN
  PERFORM 1 FROM matches WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN false; END IF;
  INSERT INTO match_presence (match_id, user_id, seen_at) VALUES (p_match_id, v_uid, now())
  ON CONFLICT (match_id, user_id) DO UPDATE SET seen_at = now();
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION opp_seen(p_match_id uuid) RETURNS TABLE (ago integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid;
BEGIN
  SELECT * INTO m FROM matches WHERE id = p_match_id AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  RETURN QUERY SELECT COALESCE((SELECT extract(epoch FROM now() - mp.seen_at)::integer FROM match_presence mp WHERE mp.match_id = p_match_id AND mp.user_id = v_opp), 0);
END $$;

CREATE OR REPLACE FUNCTION claim_forfeit(p_match_id uuid) RETURNS SETOF matches
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid; v_seen timestamptz;
BEGIN
  SELECT * INTO m FROM matches
  WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black)
  FOR UPDATE;
  IF NOT FOUND OR m.left_by IS NOT NULL THEN RETURN; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  SELECT seen_at INTO v_seen FROM match_presence WHERE match_id = p_match_id AND user_id = v_opp;
  IF v_seen IS NULL OR v_seen > now() - interval '70 seconds' THEN RETURN; END IF;
  IF m.robots > 0 AND m.game_type = 'friends' THEN
    UPDATE matches SET left_by = v_opp, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  ELSE
    UPDATE matches SET status = 'finished', winner = v_uid, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  END IF;
  RETURN NEXT m;
END $$;

REVOKE EXECUTE ON FUNCTION match_ping(uuid), opp_seen(uuid), claim_forfeit(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION match_ping(uuid), opp_seen(uuid), claim_forfeit(uuid) TO ludo_app;
