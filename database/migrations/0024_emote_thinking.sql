-- 0024: allow the thinking-face emoji in online matches. Run once in the Supabase SQL editor.

CREATE OR REPLACE FUNCTION send_emote(p_match_id uuid, p_emoji text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := require_uid();
BEGIN
  IF p_emoji NOT IN ('👍','😂','😮','😡','👏','⏱️','🤔','🎉','🤝') THEN RETURN false; END IF;
  PERFORM 1 FROM matches WHERE id = p_match_id AND status = 'active' AND v_uid IN (player_white, player_black);
  IF NOT FOUND THEN RETURN false; END IF;
  PERFORM 1 FROM match_emotes WHERE match_id = p_match_id AND sender = v_uid AND created_at > now() - interval '3 seconds';
  IF FOUND THEN RETURN false; END IF;
  DELETE FROM match_emotes WHERE created_at < now() - interval '1 hour';
  INSERT INTO match_emotes (match_id, sender, emoji) VALUES (p_match_id, v_uid, p_emoji);
  RETURN true;
END $$;

REVOKE EXECUTE ON FUNCTION send_emote(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION send_emote(uuid, text) TO ludo_app;
