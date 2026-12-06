-- 1.0.3.94: the two players of a match (name only), so the match intro can show both cards.
-- Only a player of that match can read it. Run once in Supabase (SQL editor), then reply "تم".

CREATE OR REPLACE FUNCTION match_players(p_match_id uuid)
RETURNS TABLE (user_id uuid, username text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.username
  FROM matches m
  JOIN profiles p ON p.id IN (m.player_white, m.player_black)
  WHERE m.id = p_match_id AND require_uid() IN (m.player_white, m.player_black)
$$;

REVOKE EXECUTE ON FUNCTION match_players(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION match_players(uuid) TO ludo_app;
