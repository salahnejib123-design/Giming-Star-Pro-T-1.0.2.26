-- XP site: every day brings brand-new questions made from numbers (never the same ones twice), and they get harder each day.
-- Run once in the Supabase SQL editor (after 0031). It must say Success.

CREATE OR REPLACE FUNCTION xp_gen_ans(p_id integer) RETURNS integer LANGUAGE sql IMMUTABLE AS $f$
  SELECT CASE
    WHEN p_id >= 7000000 THEN ((p_id - 7000000) / 1000) * ((p_id - 7000000) % 1000)
    WHEN p_id >= 6000000 THEN (p_id - 6000000) * (p_id - 6000000)
    WHEN p_id >= 5000000 THEN (((p_id - 5000000) / 100) * power(((p_id - 5000000) % 100), 4))::integer
    WHEN p_id >= 4000000 THEN ((p_id - 4000000) / 10000) + 4 * (((p_id - 4000000) / 100) % 100)
    WHEN p_id >= 3000000 THEN ((p_id - 3000000) / 1000) - ((p_id - 3000000) % 1000)
    WHEN p_id >= 2000000 THEN ((p_id - 2000000) / 1000) + ((p_id - 2000000) % 1000)
    ELSE ((p_id - 1000000) / 1000) * ((p_id - 1000000) % 1000) END
$f$;

DROP FUNCTION IF EXISTS xp_state();
CREATE OR REPLACE FUNCTION xp_state() RETURNS TABLE (done integer[], right_n integer, dia integer, spins integer, guessed boolean, tries integer, wait_coins integer, wait_dia integer, wait_xp integer, qset integer[])
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; cq integer[] := ARRAY[]::integer[]; tq integer[] := ARRAY[]::integer[]; v integer;
  lv integer := GREATEST(0, d - DATE '2026-12-30'); av integer[]; t integer; cap integer; a integer; b integer; g integer := 0;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.qset IS NULL THEN
    av := ARRAY[0, 1, 2, 5];
    IF lv >= 2 THEN av := av || 3; END IF;
    IF lv >= 3 THEN av := av || 6; END IF;
    IF lv >= 5 THEN av := av || 4; END IF;
    cap := LEAST(990, 12 + lv * 8);
    WHILE cardinality(cq) < 15 AND g < 1000 LOOP
      g := g + 1; t := av[1 + floor(random() * cardinality(av))::integer];
      IF t = 0 THEN v := 1000000 + (2 + floor(random() * LEAST(98, 4 + lv * 2))::integer) * 1000 + (2 + floor(random() * LEAST(98, 3 + lv))::integer);
      ELSIF t = 1 THEN v := 2000000 + (5 + floor(random() * cap)::integer) * 1000 + (5 + floor(random() * cap)::integer);
      ELSIF t = 2 THEN a := 10 + floor(random() * cap)::integer; b := 3 + floor(random() * (a - 4))::integer; v := 3000000 + a * 1000 + b;
      ELSIF t = 3 THEN v := 4000000 + (1 + floor(random() * LEAST(50, 9 + lv / 2))::integer) * 10000 + (2 + floor(random() * LEAST(40, 6 + lv / 2))::integer) * 100;
      ELSIF t = 4 THEN v := 5000000 + (2 + floor(random() * 8)::integer) * 100 + (2 + floor(random() * LEAST(4, 1 + lv / 10))::integer);
      ELSIF t = 5 THEN v := 6000000 + 3 + floor(random() * LEAST(96, 6 + lv))::integer;
      ELSE v := 7000000 + (1 + floor(random() * LEAST(19, 4 + lv / 3))::integer) * 1000 + (1 + floor(random() * LEAST(99, 9 + lv))::integer); END IF;
      IF NOT (v = ANY(cq)) THEN cq := cq || v; END IF;
    END LOOP;
    g := 0;
    WHILE cardinality(tq) < 10 AND g < 1000 LOOP
      g := g + 1;
      a := 2 + floor(random() * LEAST(98, 4 + lv * 2))::integer; b := 2 + floor(random() * LEAST(98, 3 + lv))::integer;
      v := 20000000 + (CASE WHEN random() < 0.5 THEN 0 ELSE 1 + floor(random() * 18)::integer END) * 1000000 + a * 1000 + b;
      IF NOT (v = ANY(tq)) THEN tq := tq || v; END IF;
    END LOOP;
    r.qset := cq || tq;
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
  IF p_qid >= 20000000 THEN a := CASE WHEN ((p_qid - 20000000) / 1000000) = 0 THEN 0 ELSE 1 END;
  ELSIF p_qid >= 1000000 THEN a := xp_gen_ans(p_qid);
  ELSIF p_qid >= 1000 THEN a := (((p_qid - 1000) / 100) * ((p_qid - 1000) % 100));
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


REVOKE ALL ON FUNCTION xp_state() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION xp_state(), xp_answer(integer, integer) TO ludo_app;
