-- 0025: the opponent's absence ends the match after exactly 60 seconds (same as a surrender). Run once in the Supabase SQL editor.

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
  IF v_seen IS NULL OR v_seen > now() - interval '60 seconds' THEN RETURN; END IF;
  IF m.robots > 0 AND m.game_type = 'friends' THEN
    UPDATE matches SET left_by = v_opp, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  ELSE
    UPDATE matches SET status = 'finished', winner = v_uid, version = version + 1, updated_at = now()
    WHERE id = m.id RETURNING * INTO m;
  END IF;
  RETURN NEXT m;
END $$;


REVOKE EXECUTE ON FUNCTION claim_forfeit(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION claim_forfeit(uuid) TO ludo_app;
