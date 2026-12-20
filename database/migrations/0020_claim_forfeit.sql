-- 0020: an absent player (no sign of life for about a minute) loses the match; the one who stayed wins it.
CREATE OR REPLACE FUNCTION claim_forfeit(p_match_id uuid) RETURNS SETOF matches
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid; v_seen timestamptz;
BEGIN
  SELECT * INTO m FROM matches
  WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black)
  FOR UPDATE;
  IF NOT FOUND OR m.left_by IS NOT NULL THEN RETURN; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  SELECT last_seen INTO v_seen FROM profiles WHERE id = v_opp;
  IF v_seen IS NOT NULL AND v_seen > now() - interval '70 seconds' THEN RETURN; END IF;
  UPDATE profiles SET last_seen = now(), is_online = true WHERE id = v_uid;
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
