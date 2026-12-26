-- 0027: a player who never reaches the match screen (app closed, no internet, never opened it) also loses after the same wait.
-- The warning window shows 6 seconds of silence first, then a 60 second countdown, so the win is claimed at 66 seconds of silence.
-- Run once in the Supabase SQL editor.

ALTER TABLE matches ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

-- seconds since the opponent last showed a sign of life; if he never did, counted from the start of the match
CREATE OR REPLACE FUNCTION opp_seen(p_match_id uuid) RETURNS TABLE (ago integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid;
BEGIN
  SELECT * INTO m FROM matches WHERE id = p_match_id AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  RETURN QUERY SELECT extract(epoch FROM now() - COALESCE((SELECT mp.seen_at FROM match_presence mp WHERE mp.match_id = p_match_id AND mp.user_id = v_opp), m.created_at))::integer;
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
  v_seen := COALESCE(v_seen, m.created_at);
  IF v_seen > now() - interval '66 seconds' THEN RETURN; END IF;
  IF m.robots > 0 AND m.game_type = 'friends' THEN
    UPDATE matches SET left_by = v_opp, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  ELSE
    UPDATE matches SET status = 'finished', winner = v_uid, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  END IF;
  RETURN NEXT m;
END $$;

REVOKE EXECUTE ON FUNCTION opp_seen(uuid), claim_forfeit(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION opp_seen(uuid), claim_forfeit(uuid) TO ludo_app;
