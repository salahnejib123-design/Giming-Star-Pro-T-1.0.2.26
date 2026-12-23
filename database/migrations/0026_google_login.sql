-- Google sign-in and cloud save (run once in the Supabase SQL editor).
-- Safe to run twice. Nothing existing is changed or removed.

CREATE TABLE IF NOT EXISTS google_accounts (
  google_sub text PRIMARY KEY,
  user_id    uuid NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE,
  email      text,
  local_name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS google_devices (
  token_hash text PRIMARY KEY,
  user_id    uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS google_devices_user_idx ON google_devices (user_id);

CREATE TABLE IF NOT EXISTS player_saves (
  user_id    uuid PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  data       jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- server-only tables: the restricted player role never touches them
REVOKE ALL ON google_accounts, google_devices, player_saves FROM PUBLIC;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ludo_app') THEN
    EXECUTE 'REVOKE ALL ON google_accounts, google_devices, player_saves FROM ludo_app';
  END IF;
END $$;
