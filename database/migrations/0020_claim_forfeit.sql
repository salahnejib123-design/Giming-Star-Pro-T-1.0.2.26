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

-- Emoji messages between the two players of a match (a few fixed symbols, one every 3 seconds)
CREATE TABLE IF NOT EXISTS match_emotes (
  id         bigserial PRIMARY KEY,
  match_id   uuid NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  sender     uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  emoji      text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS match_emotes_match_idx ON match_emotes (match_id, id);
REVOKE ALL ON match_emotes FROM PUBLIC, ludo_app;

CREATE OR REPLACE FUNCTION send_emote(p_match_id uuid, p_emoji text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid();
BEGIN
  IF p_emoji NOT IN ('👍','😂','😮','😡','👏','⏱️','🎉','🤝') THEN RETURN false; END IF;
  PERFORM 1 FROM matches WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN false; END IF;
  PERFORM 1 FROM match_emotes WHERE match_id = p_match_id AND sender = v_uid AND created_at > now() - interval '3 seconds';
  IF FOUND THEN RETURN false; END IF;
  DELETE FROM match_emotes WHERE created_at < now() - interval '1 hour';
  INSERT INTO match_emotes (match_id, sender, emoji) VALUES (p_match_id, v_uid, p_emoji);
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION get_emotes(p_match_id uuid, p_after bigint) RETURNS TABLE (id bigint, emoji text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid();
BEGIN
  RETURN QUERY
  SELECT e.id, e.emoji FROM match_emotes e
  JOIN matches m ON m.id = e.match_id AND v_uid IN (m.player_white, m.player_black)
  WHERE e.match_id = p_match_id AND e.sender <> v_uid AND e.id > COALESCE(p_after, 0)
    AND e.created_at > now() - interval '10 seconds'
  ORDER BY e.id;
END $$;

REVOKE EXECUTE ON FUNCTION send_emote(uuid, text), get_emotes(uuid, bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION send_emote(uuid, text), get_emotes(uuid, bigint) TO ludo_app;
