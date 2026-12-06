-- 1.0.3.91 (draft): random online opponents.
-- A player who presses "find an opponent" waits in a queue. When a second waiting
-- player of the same game type is online, a match is created between them.
-- Run once in Supabase (SQL editor), then reply "تم".

CREATE TABLE IF NOT EXISTS matchmaking_queue (
  user_id   uuid PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  game_type text NOT NULL CHECK (game_type IN ('friends','chess')),   -- 'friends' = online Ludo
  joined_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE matchmaking_queue ENABLE ROW LEVEL SECURITY;   -- no policies: only the functions below touch it

-- Join the queue. Returns the new match id if an opponent was found at once, otherwise NULL.
CREATE OR REPLACE FUNCTION join_random_queue(p_game_type text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_uid uuid := require_uid();
  v_other record;
  v_match uuid;
  v_state jsonb;
  v_white uuid; v_black uuid;
BEGIN
  IF p_game_type NOT IN ('friends','chess') THEN
    RAISE EXCEPTION 'invalid_game_type' USING ERRCODE = '22023';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext('matchmaking:' || p_game_type));

  -- forget waiting players who left (no answer for 30 seconds)
  DELETE FROM matchmaking_queue WHERE joined_at < now() - interval '30 seconds';
  DELETE FROM matchmaking_queue WHERE user_id = v_uid;

  -- take the longest-waiting opponent who is online
  SELECT q.user_id INTO v_other
  FROM matchmaking_queue q
  JOIN profiles p ON p.id = q.user_id
  WHERE q.game_type = p_game_type AND q.user_id <> v_uid
    AND p.last_seen >= online_cutoff()
  ORDER BY q.joined_at
  LIMIT 1;

  IF NOT FOUND THEN
    INSERT INTO matchmaking_queue (user_id, game_type) VALUES (v_uid, p_game_type);
    RETURN NULL;
  END IF;

  DELETE FROM matchmaking_queue WHERE user_id = v_other.user_id;

  -- random colours
  IF random() < 0.5 THEN v_white := v_uid; v_black := v_other.user_id;
  ELSE v_white := v_other.user_id; v_black := v_uid; END IF;

  v_state := CASE WHEN p_game_type = 'chess'
    THEN jsonb_build_object('fen','rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
                            'turn','w','moves','[]'::jsonb)
    ELSE jsonb_build_object('turn','w','moves','[]'::jsonb) END;

  INSERT INTO matches (challenge_id, player_white, player_black, game_type, state, robots, diff)
  VALUES (NULL, v_white, v_black, p_game_type, v_state, 0, 'normal')
  RETURNING id INTO v_match;
  RETURN v_match;
END $$;

-- Leave the queue (the player pressed cancel, or the 30 seconds ran out).
CREATE OR REPLACE FUNCTION leave_random_queue() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  DELETE FROM matchmaking_queue WHERE user_id = require_uid();
END $$;

REVOKE EXECUTE ON FUNCTION join_random_queue(text), leave_random_queue() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION join_random_queue(text), leave_random_queue() TO ludo_app;
