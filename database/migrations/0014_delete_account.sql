-- 1.0.3.50: the signed-in player can delete the account permanently.
-- Deleting the profile removes its credentials, sessions, friends, challenges and matches (ON DELETE CASCADE).
-- Run once in Supabase (SQL editor), then reply "تم".
CREATE OR REPLACE FUNCTION delete_account(p_user_id uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  DELETE FROM profiles WHERE id = p_user_id
$$;

REVOKE EXECUTE ON FUNCTION delete_account(uuid) FROM PUBLIC, ludo_app;
