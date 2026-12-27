-- Master Ludo XP site (the white page opened from Settings > Account).
-- Rewards are decided here on the server, put in a waiting list, and the game collects them when it opens.
-- Run once in the Supabase SQL editor (New query > paste > Run, it must say Success).

CREATE TABLE IF NOT EXISTS xp_q (qid integer PRIMARY KEY, ans integer NOT NULL);
INSERT INTO xp_q (qid, ans) VALUES
 (1,1),(2,2),(3,0),(4,1),(5,3),(6,0),(7,2),(8,1),(9,0),(10,2),(11,3),(12,1),(13,0),(14,2),(15,1),(16,3),
 (101,1),(102,0),(103,1),(104,0),(105,1),(106,0),(107,0),(108,1),(109,1),(110,0),(111,1),(112,0)
ON CONFLICT (qid) DO UPDATE SET ans = EXCLUDED.ans;

CREATE TABLE IF NOT EXISTS xp_done (
  user_id uuid NOT NULL, day date NOT NULL, qid integer NOT NULL, ok boolean NOT NULL,
  PRIMARY KEY (user_id, day, qid));

CREATE TABLE IF NOT EXISTS xp_day (
  user_id uuid NOT NULL, day date NOT NULL,
  dia integer NOT NULL DEFAULT 0, secret integer, tries integer NOT NULL DEFAULT 0, guessed boolean NOT NULL DEFAULT false,
  spun boolean NOT NULL DEFAULT false,
  PRIMARY KEY (user_id, day));

CREATE TABLE IF NOT EXISTS xp_grants (
  id bigserial PRIMARY KEY, user_id uuid NOT NULL,
  coins integer NOT NULL DEFAULT 0, dia integer NOT NULL DEFAULT 0, xp integer NOT NULL DEFAULT 0, skin text,
  reason text, created_at timestamptz NOT NULL DEFAULT now(), collected_at timestamptz);
CREATE INDEX IF NOT EXISTS xp_grants_wait ON xp_grants (user_id) WHERE collected_at IS NULL;

ALTER TABLE xp_q ENABLE ROW LEVEL SECURITY;
ALTER TABLE xp_done ENABLE ROW LEVEL SECURITY;
ALTER TABLE xp_day ENABLE ROW LEVEL SECURITY;
ALTER TABLE xp_grants ENABLE ROW LEVEL SECURITY;

-- the state shown on the site
CREATE OR REPLACE FUNCTION xp_state() RETURNS TABLE (done integer[], right_n integer, dia integer, spun boolean, guessed boolean, tries integer, wait_coins integer, wait_dia integer, wait_xp integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d;
  RETURN QUERY SELECT
    COALESCE((SELECT array_agg(x.qid) FROM xp_done x WHERE x.user_id = v_uid AND x.day = d), ARRAY[]::integer[]),
    (SELECT count(*)::integer FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.ok),
    r.dia, r.spun, r.guessed, r.tries,
    COALESCE((SELECT sum(g.coins)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0),
    COALESCE((SELECT sum(g.dia)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0),
    COALESCE((SELECT sum(g.xp)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0);
END $$;

-- answer one question (each question once a day, at most 20 right answers a day)
CREATE OR REPLACE FUNCTION xp_answer(p_qid integer, p_choice integer) RETURNS TABLE (ok boolean, right_ans integer, coins integer, dia integer, xp integer, capped boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; a integer; n integer; g integer := 0; gd integer := 0; r xp_day; good boolean;
BEGIN
  SELECT q.ans INTO a FROM xp_q q WHERE q.qid = p_qid;
  IF a IS NULL THEN RAISE EXCEPTION 'bad_question'; END IF;
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF EXISTS (SELECT 1 FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.qid = p_qid) THEN RAISE EXCEPTION 'already_done'; END IF;
  good := (p_choice = a);
  INSERT INTO xp_done (user_id, day, qid, ok) VALUES (v_uid, d, p_qid, good);
  SELECT count(*)::integer INTO n FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.ok;
  IF NOT good THEN RETURN QUERY SELECT false, a, 0, 0, 0, false; RETURN; END IF;
  IF n > 20 THEN RETURN QUERY SELECT true, a, 0, 0, 0, true; RETURN; END IF;
  IF n % 5 = 0 THEN gd := LEAST(2, 10 - r.dia); IF gd < 0 THEN gd := 0; END IF; END IF;
  UPDATE xp_day SET dia = dia + gd WHERE user_id = v_uid AND day = d;
  INSERT INTO xp_grants (user_id, coins, dia, xp, reason) VALUES (v_uid, 5, gd, 10, 'quiz');
  RETURN QUERY SELECT true, a, 5, gd, 10, false;
END $$;

-- guessing game: one secret number from 1 to 20, four tries, once a day
CREATE OR REPLACE FUNCTION xp_guess(p_n integer) RETURNS TABLE (res text, tries_left integer, coins integer, dia integer, xp integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; gd integer := 0;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.guessed OR r.tries >= 4 THEN RETURN QUERY SELECT 'over'::text, 0, 0, 0, 0; RETURN; END IF;
  IF p_n IS NULL OR p_n < 1 OR p_n > 20 THEN RAISE EXCEPTION 'bad_number'; END IF;
  IF r.secret IS NULL THEN r.secret := 1 + floor(random() * 20)::integer; END IF;
  r.tries := r.tries + 1;
  IF p_n = r.secret THEN
    gd := LEAST(1, 10 - r.dia); IF gd < 0 THEN gd := 0; END IF;
    UPDATE xp_day SET secret = r.secret, tries = r.tries, guessed = true, dia = dia + gd WHERE user_id = v_uid AND day = d;
    INSERT INTO xp_grants (user_id, coins, dia, xp, reason) VALUES (v_uid, 15, gd, 20, 'guess');
    RETURN QUERY SELECT 'win'::text, 4 - r.tries, 15, gd, 20;
  ELSE
    UPDATE xp_day SET secret = r.secret, tries = r.tries WHERE user_id = v_uid AND day = d;
    RETURN QUERY SELECT (CASE WHEN r.tries >= 4 THEN 'lose' WHEN p_n < r.secret THEN 'up' ELSE 'down' END)::text, 4 - r.tries, 0, 0, 0;
  END IF;
END $$;

-- spinning wheel: once a day
CREATE OR REPLACE FUNCTION xp_spin() RETURNS TABLE (slot integer, coins integer, dia integer, xp integer, skin text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; x integer; s integer; c integer := 0; gd integer := 0; p integer := 0; k text := NULL;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.spun THEN RAISE EXCEPTION 'already_spun'; END IF;
  x := floor(random() * 100)::integer;
  -- slots: 0=20 coins 1=50 coins 2=100 coins 3=30 xp 4=1 diamond 5=2 diamonds 6=free piece 7=60 xp
  IF x < 30 THEN s := 0; c := 20;
  ELSIF x < 52 THEN s := 1; c := 50;
  ELSIF x < 64 THEN s := 2; c := 100;
  ELSIF x < 80 THEN s := 3; p := 30;
  ELSIF x < 90 THEN s := 4; gd := 1;
  ELSIF x < 95 THEN s := 5; gd := 2;
  ELSIF x < 97 THEN s := 6; k := (ARRAY['moon','flame','clover'])[1 + floor(random() * 3)::integer];
  ELSE s := 7; p := 60; END IF;
  IF gd > 0 THEN gd := LEAST(gd, GREATEST(0, 10 - r.dia)); END IF;
  UPDATE xp_day SET spun = true, dia = dia + gd WHERE user_id = v_uid AND day = d;
  INSERT INTO xp_grants (user_id, coins, dia, xp, skin, reason) VALUES (v_uid, c, gd, p, k, 'spin');
  RETURN QUERY SELECT s, c, gd, p, k;
END $$;

-- the game takes everything that is waiting
CREATE OR REPLACE FUNCTION xp_collect() RETURNS TABLE (coins integer, dia integer, xp integer, skins text[])
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid();
BEGIN
  RETURN QUERY
  WITH t AS (UPDATE xp_grants g SET collected_at = now() WHERE g.user_id = v_uid AND g.collected_at IS NULL RETURNING g.coins, g.dia, g.xp, g.skin)
  SELECT COALESCE(sum(t.coins), 0)::integer, COALESCE(sum(t.dia), 0)::integer, COALESCE(sum(t.xp), 0)::integer,
         COALESCE(array_agg(t.skin) FILTER (WHERE t.skin IS NOT NULL), ARRAY[]::text[]) FROM t;
END $$;

REVOKE ALL ON FUNCTION xp_state(), xp_answer(integer, integer), xp_guess(integer), xp_spin(), xp_collect() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION xp_state(), xp_answer(integer, integer), xp_guess(integer), xp_spin(), xp_collect() TO ludo_app;
