-- 0022: how many seconds ago the other player of my match last showed a sign of life.
CREATE OR REPLACE FUNCTION opp_seen(p_match_id uuid) RETURNS TABLE (ago integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid(); m matches; v_opp uuid;
BEGIN
  SELECT * INTO m FROM matches WHERE id = p_match_id AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN; END IF;
  v_opp := CASE WHEN v_uid = m.player_white THEN m.player_black ELSE m.player_white END;
  RETURN QUERY SELECT COALESCE(extract(epoch FROM now() - p.last_seen)::integer, 0) FROM profiles p WHERE p.id = v_opp;
END $$;
REVOKE EXECUTE ON FUNCTION opp_seen(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION opp_seen(uuid) TO ludo_app;
