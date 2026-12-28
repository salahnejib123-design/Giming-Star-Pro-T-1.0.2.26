-- The ranking now lists EVERY registered player, even one who never played online (0 games = 0 XP, placed after those who did).
-- Run once in the Supabase SQL editor (after 0030). It must say Success.

CREATE OR REPLACE FUNCTION leaderboard(p_query text DEFAULT '', p_offset integer DEFAULT 0, p_limit integer DEFAULT 50)
RETURNS TABLE (rank integer, user_id uuid, username text, xp integer, games integer, wins integer, is_online boolean, relation text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_uid uuid := require_uid();
  v_q text := btrim(coalesce(p_query, ''));
  v_like text := '%' || replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
BEGIN
  RETURN QUERY
  WITH played AS (
    SELECT m.player_white AS uid, (m.winner = m.player_white) AS won FROM matches m WHERE m.status = 'finished' AND m.robots = 0
    UNION ALL
    SELECT m.player_black AS uid, (m.winner = m.player_black) AS won FROM matches m WHERE m.status = 'finished' AND m.robots = 0
  ),
  stats AS (
    SELECT pl.uid, count(*)::int AS games, (count(*) FILTER (WHERE pl.won))::int AS wins FROM played pl GROUP BY pl.uid
  ),
  scored AS (
    SELECT p.id AS uid, p.username AS uname, p.last_seen,
           COALESCE(s.games, 0) AS games, COALESCE(s.wins, 0) AS wins,
           (COALESCE(s.games, 0) * 10 + COALESCE(s.wins, 0) * 30 + COALESCE((SELECT sum(g.xp) FROM xp_grants g WHERE g.user_id = p.id), 0))::int AS pts
    FROM profiles p LEFT JOIN stats s ON s.uid = p.id
  ),
  ranked AS (
    SELECT sc.uid, sc.uname, sc.pts AS xp, sc.games, sc.wins, (sc.last_seen >= online_cutoff()) AS online,
           row_number() OVER (ORDER BY sc.pts DESC, sc.wins DESC, sc.uname)::int AS rk
    FROM scored sc
  )
  SELECT r.rk, r.uid, r.uname, r.xp, r.games, r.wins, COALESCE(r.online, false),
         CASE WHEN f.status = 'accepted' THEN 'friend'
              WHEN f.status = 'pending' AND f.user_a = v_uid THEN 'sent'
              WHEN f.status = 'pending' THEN 'incoming'
              ELSE 'none' END
  FROM ranked r
  LEFT JOIN friendships f ON (f.user_a = v_uid AND f.user_b = r.uid) OR (f.user_b = v_uid AND f.user_a = r.uid)
  WHERE v_q = '' OR r.uname ILIKE v_like
  ORDER BY CASE WHEN v_q = '' THEN 0 WHEN lower(r.uname) = lower(v_q) THEN 0 WHEN r.uname ILIKE v_q || '%' THEN 1 ELSE 2 END, r.rk
  LIMIT least(greatest(coalesce(p_limit, 50), 1), 100) OFFSET greatest(coalesce(p_offset, 0), 0);
END $$;

REVOKE EXECUTE ON FUNCTION leaderboard(text, integer, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION leaderboard(text, integer, integer) TO ludo_app;
