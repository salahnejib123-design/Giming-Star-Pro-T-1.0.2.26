-- Full account deletion: every row that mentions the player is removed, as if the account never existed.
-- Run once in Supabase (SQL editor), then reply "تم".
CREATE OR REPLACE FUNCTION delete_account(p_user_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  DELETE FROM matchmaking_queue WHERE user_id = p_user_id;
  DELETE FROM matches WHERE player_white = p_user_id OR player_black = p_user_id OR winner = p_user_id;
  DELETE FROM challenges WHERE from_user = p_user_id OR to_user = p_user_id;
  DELETE FROM friendships WHERE user_a = p_user_id OR user_b = p_user_id;
  DELETE FROM sessions WHERE user_id = p_user_id;
  DELETE FROM credentials WHERE user_id = p_user_id;
  DELETE FROM profiles WHERE id = p_user_id;
END
$$;

REVOKE EXECUTE ON FUNCTION delete_account(uuid) FROM PUBLIC, ludo_app;
