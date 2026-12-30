-- Stronger wheel: small coin prizes are rarer; XP, diamonds and free shop pieces come up more often.
-- Run once in the Supabase SQL editor (after 0031). It must say Success.

CREATE OR REPLACE FUNCTION xp_spin() RETURNS TABLE (slot integer, coins integer, dia integer, xp integer, skin text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
#variable_conflict use_column
DECLARE v_uid uuid := require_uid(); d date := (now() AT TIME ZONE 'utc')::date; r xp_day; x integer; s integer; c integer := 0; gd integer := 0; p integer := 0; k text := NULL;
BEGIN
  INSERT INTO xp_day (user_id, day) VALUES (v_uid, d) ON CONFLICT DO NOTHING;
  SELECT * INTO r FROM xp_day WHERE user_id = v_uid AND day = d FOR UPDATE;
  IF r.spins >= 2 THEN RAISE EXCEPTION 'already_spun'; END IF;
  x := floor(random() * 100)::integer;
  IF x < 8 THEN s := 0; c := 20;
  ELSIF x < 20 THEN s := 1; c := 50;
  ELSIF x < 34 THEN s := 2; c := 100;
  ELSIF x < 54 THEN s := 3; p := 30;
  ELSIF x < 66 THEN s := 4; gd := 1;
  ELSIF x < 76 THEN s := 5; gd := 2;
  ELSIF x < 88 THEN s := 6; k := (ARRAY['moon','flame','clover'])[1 + floor(random() * 3)::integer];
  ELSE s := 7; p := 60; END IF;
  IF gd > 0 THEN gd := LEAST(gd, GREATEST(0, 10 - r.dia)); END IF;
  UPDATE xp_day SET spins = spins + 1, spun = (spins + 1 >= 2), dia = dia + gd WHERE user_id = v_uid AND day = d;
  INSERT INTO xp_grants (user_id, coins, dia, xp, skin, reason) VALUES (v_uid, c, gd, p, k, 'spin');
  RETURN QUERY SELECT s, c, gd, p, k;
END $$;

REVOKE ALL ON FUNCTION xp_spin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION xp_spin() TO ludo_app;
