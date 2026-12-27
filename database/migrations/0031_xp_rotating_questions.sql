-- XP site: questions change every day for every player, with no repeat until the whole bank was seen; two wheel spins a day.
-- Run once in the Supabase SQL editor (New query > paste > Run, it must say Success). Run it after 0028 and 0029.

-- more questions: quiz ids 17-40 (answer = number of the right option), true or false ids 113-130 (0 = true, 1 = false)
INSERT INTO xp_q (qid, ans) VALUES
 (17,0),(18,1),(19,0),(20,1),(21,1),(22,1),(23,0),(24,1),(25,2),(26,1),(27,2),(28,1),(29,0),(30,1),(31,0),(32,1),(33,2),(34,1),(35,0),(36,1),(37,2),(38,0),(39,2),(40,1),
 (113,0),(114,1),(115,0),(116,1),(117,0),(118,1),(119,0),(120,1),(121,0),(122,1),(123,0),(124,1),(125,0),(126,1),(127,0),(128,1),(129,0),(130,1)
ON CONFLICT (qid) DO UPDATE SET ans = EXCLUDED.ans;
-- ids from 1000 up are multiplication questions made by the server: id = 1000 + a * 100 + b, the right answer is a x b

ALTER TABLE xp_day ADD COLUMN IF NOT EXISTS qset integer[];
ALTER TABLE xp_day ADD COLUMN IF NOT EXISTS spins integer NOT NULL DEFAULT 0;
UPDATE xp_day SET spins = 1 WHERE spun AND spins = 0;

CREATE TABLE IF NOT EXISTS xp_hist (user_id uuid NOT NULL, qid integer NOT NULL, PRIMARY KEY (user_id, qid));
ALTER TABLE xp_hist ENABLE ROW LEVEL SECURITY;

-- picks questions this player has not seen yet; when the bank is used up it starts again (never the same ones twice in a row)
CREATE OR REPLACE FUNCTION xp_pick(p_uid uuid, p_lo integer, p_hi integer, p_n integer) RETURNS integer[]
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE got integer[]; more integer[];
BEGIN
  SELECT COALESCE(array_agg(s.qid), ARRAY[]::integer[]) INTO got FROM (
    SELECT x.qid FROM xp_q x WHERE x.qid BETWEEN p_lo AND p_hi
      AND NOT EXISTS (SELECT 1 FROM xp_hist h WHERE h.user_id = p_uid AND h.qid = x.qid) ORDER BY random() LIMIT p_n) s;
  IF cardinality(got) < p_n THEN
    DELETE FROM xp_hist h WHERE h.user_id = p_uid AND h.qid BETWEEN p_lo AND p_hi;
    SELECT COALESCE(array_agg(s.qid), ARRAY[]::integer[]) INTO more FROM (
      SELECT x.qid FROM xp_q x WHERE x.qid BETWEEN p_lo AND p_hi AND NOT (x.qid = ANY(got)) ORDER BY random() LIMIT p_n - cardinality(got)) s;
    got := got || more;
  END IF;
  INSERT INTO xp_hist (user_id, qid) SELECT p_uid, u FROM unnest(got) u ON CONFLICT DO NOTHING;
  RETURN got;
END $$;
REVOKE ALL ON FUNCTION xp_pick(uuid, integer, integer, integer) FROM PUBLIC;

DROP FUNCTION IF EXISTS xp_state();
CREATE OR REPLACE FUNCTION xp_state() RETURNS TABLE (done integer[], right_n integer, dia integer, spins integer, guessed boolean, tries integer, wait_coins integer, wait_dia integer, wait_xp integer, qset integer[])
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; m integer[] := ARRAY[]::integer[]; v integer;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.qset IS NULL THEN
    WHILE cardinality(m) < 5 LOOP
      v := 1000 + (2 + floor(random() * 11))::integer * 100 + (2 + floor(random() * 11))::integer;
      IF NOT (v = ANY(m)) THEN m := m || v; END IF;
    END LOOP;
    r.qset := xp_pick(v_uid, 1, 100, 10) || m || xp_pick(v_uid, 101, 200, 10);
    UPDATE xp_day SET qset = r.qset WHERE user_id = v_uid AND day = d;
  END IF;
  RETURN QUERY SELECT
    COALESCE((SELECT array_agg(x.qid) FROM xp_done x WHERE x.user_id = v_uid AND x.day = d), ARRAY[]::integer[]),
    (SELECT count(*)::integer FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.ok),
    r.dia, r.spins, r.guessed, r.tries,
    COALESCE((SELECT sum(g.coins)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0),
    COALESCE((SELECT sum(g.dia)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0),
    COALESCE((SELECT sum(g.xp)::integer FROM xp_grants g WHERE g.user_id = v_uid AND g.collected_at IS NULL), 0),
    r.qset;
END $$;

-- answer one question of today's set (choice -1 = time is over); math questions send the number itself
CREATE OR REPLACE FUNCTION xp_answer(p_qid integer, p_choice integer) RETURNS TABLE (ok boolean, right_ans integer, coins integer, dia integer, xp integer, capped boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; a integer; n integer; gd integer := 0; r xp_day; good boolean;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.qset IS NULL OR NOT (p_qid = ANY(r.qset)) THEN RAISE EXCEPTION 'not_assigned'; END IF;
  IF p_qid >= 1000 THEN a := (((p_qid - 1000) / 100) * ((p_qid - 1000) % 100));
  ELSE SELECT q.ans INTO a FROM xp_q q WHERE q.qid = p_qid; END IF;
  IF a IS NULL THEN RAISE EXCEPTION 'bad_question'; END IF;
  IF EXISTS (SELECT 1 FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.qid = p_qid) THEN RAISE EXCEPTION 'already_done'; END IF;
  good := (p_choice = a);
  INSERT INTO xp_done (user_id, day, qid, ok) VALUES (v_uid, d, p_qid, good);
  SELECT count(*)::integer INTO n FROM xp_done x WHERE x.user_id = v_uid AND x.day = d AND x.ok;
  IF NOT good THEN RETURN QUERY SELECT false, a, 0, 0, 0, false; RETURN; END IF;
  IF n > 20 THEN RETURN QUERY SELECT true, a, 0, 0, 0, true; RETURN; END IF;
  IF n % 5 = 0 THEN gd := GREATEST(0, LEAST(2, 10 - r.dia)); END IF;
  UPDATE xp_day SET dia = dia + gd WHERE user_id = v_uid AND day = d;
  INSERT INTO xp_grants (user_id, coins, dia, xp, reason) VALUES (v_uid, 5, gd, 10, 'quiz');
  RETURN QUERY SELECT true, a, 5, gd, 10, false;
END $$;

-- wheel: two spins a day
CREATE OR REPLACE FUNCTION xp_spin() RETURNS TABLE (slot integer, coins integer, dia integer, xp integer, skin text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; x integer; s integer; c integer := 0; gd integer := 0; p integer := 0; k text := NULL;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.spins >= 2 THEN RAISE EXCEPTION 'already_spun'; END IF;
  x := floor(random() * 100)::integer;
  IF x < 30 THEN s := 0; c := 20;
  ELSIF x < 52 THEN s := 1; c := 50;
  ELSIF x < 64 THEN s := 2; c := 100;
  ELSIF x < 80 THEN s := 3; p := 30;
  ELSIF x < 90 THEN s := 4; gd := 1;
  ELSIF x < 95 THEN s := 5; gd := 2;
  ELSIF x < 97 THEN s := 6; k := (ARRAY['moon','flame','clover'])[1 + floor(random() * 3)::integer];
  ELSE s := 7; p := 60; END IF;
  IF gd > 0 THEN gd := LEAST(gd, GREATEST(0, 10 - r.dia)); END IF;
  UPDATE xp_day SET spins = spins + 1, spun = (spins + 1 >= 2), dia = dia + gd WHERE user_id = v_uid AND day = d;
  INSERT INTO xp_grants (user_id, coins, dia, xp, skin, reason) VALUES (v_uid, c, gd, p, k, 'spin');
  RETURN QUERY SELECT s, c, gd, p, k;
END $$;

REVOKE ALL ON FUNCTION xp_state() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION xp_state(), xp_answer(integer, integer), xp_spin() TO ludo_app;
