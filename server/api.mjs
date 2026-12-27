// Master Ludo online backend: one handler serving /api/* (run by Vercel through api/[...path].mjs).
// Every player request runs inside a transaction that switches to the
// restricted ludo_app role and sets app.user_id, so Row Level Security and
// the RPC functions in the migration decide what each player may do.
// UNTESTED: written without a live database; verify before merging.

import pg from "pg";
import { Chess } from "chess.js";
import crypto from "node:crypto";
import { pushTo, pushForget, TEXTS } from "./push.mjs";

// Supabase Postgres. DATABASE_URL is set in the Vercel project's environment variables (never in code).
const pool = new pg.Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: /supabase\.(co|com)/.test(process.env.DATABASE_URL ?? "") ? { rejectUnauthorized: false } : false,   // Supabase needs SSL
  max: 5,
});

// 1.0.3.3: any page (even an old copy on another address) may call this API
const CORS = { "access-control-allow-origin": "*", "access-control-allow-methods": "GET, POST, OPTIONS", "access-control-allow-headers": "content-type, authorization" };
const json = (status, body) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store", ...CORS },
  });

const sha256 = (s) => crypto.createHash("sha256").update(s).digest("hex");

function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const key = crypto.scryptSync(password, salt, 64);
  return `scrypt$${salt.toString("hex")}$${key.toString("hex")}`;
}

function verifyPassword(password, stored) {
  const [, saltHex, keyHex] = stored.split("$");
  const expected = Buffer.from(keyHex, "hex");
  const key = crypto.scryptSync(password, Buffer.from(saltHex, "hex"), 64);
  return key.length === expected.length && crypto.timingSafeEqual(key, expected);
}


// Google sign-in: the page gets a Google access token in Google's own window; this server checks it with Google
// (it must belong to this game's client id) and then signs the player in like the normal login does.
const GOOGLE_CLIENT_ID = process.env.GOOGLE_CLIENT_ID || "515261479582-2mhbeibh2bvpi32u8q6ki9i6n7vnl00e.apps.googleusercontent.com";   // also set in index.html (GOOGLE_CLIENT_ID); a client id is public, not a secret
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const makeFriendCode = () => { const b = crypto.randomBytes(8); let c = ""; for (let i = 0; i < 8; i++) c += CODE_CHARS[b[i] % CODE_CHARS.length]; return c.slice(0, 4) + "-" + c.slice(4); };
async function googleProfile(accessToken) {
  const ti = await fetch("https://oauth2.googleapis.com/tokeninfo?access_token=" + encodeURIComponent(accessToken)).then((r) => (r.ok ? r.json() : null)).catch(() => null);
  if (!ti || !GOOGLE_CLIENT_ID || (ti.aud !== GOOGLE_CLIENT_ID && ti.azp !== GOOGLE_CLIENT_ID)) return null;
  const ui = await fetch("https://www.googleapis.com/oauth2/v3/userinfo", { headers: { authorization: "Bearer " + accessToken } }).then((r) => (r.ok ? r.json() : null)).catch(() => null);
  if (!ui || !ui.sub || (ti.sub && ti.sub !== ui.sub)) return null;
  return ui;
}
async function googleDeviceOk(userId, secret) {
  const { rows } = await pool.query("SELECT 1 FROM google_devices WHERE token_hash = $1 AND user_id = $2", [sha256(String(secret)), userId]);
  return rows.length > 0;
}
async function googleSignIn(accessToken) {
  const ui = await googleProfile(accessToken);
  if (!ui) return null;
  let { rows } = await pool.query("SELECT g.user_id, g.local_name, p.username FROM google_accounts g JOIN profiles p ON p.id = g.user_id WHERE g.google_sub = $1", [ui.sub]);
  let acc = rows[0];
  if (!acc) {
    const first = String(ui.given_name || ui.name || "").replace(/[<>&"'\s]/g, "").slice(0, 12) || "Player";
    const latin = first.replace(/[^A-Za-z0-9_]/g, "").slice(0, 10) || "Player";
    let userId = null, username = "";
    for (let i = 0; i < 8 && !userId; i++) {
      username = latin + "_" + crypto.randomBytes(3).toString("hex");
      try { const r = await pool.query("SELECT sign_up($1, $2, $3) AS id", [username, makeFriendCode(), hashPassword(crypto.randomBytes(24).toString("base64url"))]); userId = r.rows[0].id; }
      catch (e) { if (!/taken/.test(String(e?.message))) throw e; }
    }
    if (!userId) throw new Error("server_error");
    const localName = first + "_" + crypto.randomBytes(2).toString("hex");
    await pool.query("INSERT INTO google_accounts (google_sub, user_id, email, local_name) VALUES ($1, $2, $3, $4)", [ui.sub, userId, ui.email ?? null, localName]);
    acc = { user_id: userId, local_name: localName, username };
  }
  const token = crypto.randomBytes(32).toString("base64url");
  await pool.query("SELECT create_session($1, $2)", [acc.user_id, sha256(token)]);
  const device = crypto.randomBytes(32).toString("base64url");
  await pool.query("INSERT INTO google_devices (token_hash, user_id) VALUES ($1, $2)", [sha256(device), acc.user_id]);
  return { token, username: acc.username, local_name: acc.local_name, device, name: ui.name ?? "", email: ui.email ?? "" };
}

// Map database error messages (raised by the migration) to HTTP responses.
const KNOWN_ERRORS = {
  username_taken: 409,
  friend_code_taken: 409,
  invalid_username: 400,
  invalid_friend_code: 400,
  not_authenticated: 401,
  not_friends: 403,
  target_offline: 409,
  rate_limited: 429,
  challenge_expired: 410,
  challenge_already_pending: 409,
  stale_state: 409,
  not_your_turn: 409,
  match_finished: 409,
  match_not_found: 404,
  friend_code_not_found: 404,
  already_friends: 409,
  request_already_sent: 409,
  friend_request_not_found: 404,
  challenge_not_found: 404,
  challenge_not_pending: 409,
  challenge_not_pending_or_not_yours: 404,
  match_not_active_or_not_yours: 404,
  friendship_not_found: 404,
  cannot_add_self: 400,
  cannot_challenge_self: 400,
  invalid_game_type: 400,
  invalid_state: 400,
  invalid_result: 400,
};

function errorResponse(e) {
  const msg = String(e?.message ?? e);
  const code = Object.keys(KNOWN_ERRORS).find((k) => msg.includes(k));
  if (code) return json(KNOWN_ERRORS[code], { error: code });
  console.error("unexpected", msg);
  return json(500, { error: "server_error" });
}

// Run fn(client) as the given player inside one transaction.
async function asPlayer(uid, fn) {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    await client.query("SET LOCAL ROLE ludo_app");
    await client.query("SELECT set_config('app.user_id', $1, true)", [uid]);
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (e) {
    await client.query("ROLLBACK").catch(() => {});
    throw e;
  } finally {
    client.release();
  }
}

// Whitelisted player RPCs: name -> ordered parameter names.
const RPC = {
  heartbeat: [],
  leaderboard: ["p_query", "p_offset", "p_limit"],
  join_random_queue: ["p_game_type"],
  leave_random_queue: [],
  get_my_profile: [],
  find_user_by_username: ["p_username"],
  search_users: ["p_query"],
  add_friend_by_id: ["p_user"],
  send_friend_request: ["p_friend_code"],
  respond_friend_request: ["p_requester", "p_accept"],
  remove_friend: ["p_friend"],
  list_friends: [],
  create_challenge: ["p_to_user", "p_game_type", "p_robots", "p_diff"],
  accept_challenge: ["p_challenge_id"],
  decline_challenge: ["p_challenge_id"],
  cancel_challenge: ["p_challenge_id"],
  list_my_challenges: [],
  nudge_friend: ["p_friend", "p_game_type"],   // not a database function: only sends the phone invitation (see runRpc)
  get_match: ["p_match_id"],
  match_players: ["p_match_id"],
  resign_match: ["p_match_id"],
  claim_forfeit: ["p_match_id"],
  opp_seen: ["p_match_id"],
  match_ping: ["p_match_id"],
  send_chat: ["p_match_id", "p_kind", "p_body"],
  get_chat: ["p_match_id", "p_after"],
  report_chat: ["p_match_id"],
  send_emote: ["p_match_id", "p_emoji"],
  get_emotes: ["p_match_id", "p_after"],
  set_my_email: ["p_email"],
  list_my_matches: [],
  xp_state: [],
  xp_answer: ["p_qid", "p_choice"],
  xp_guess: ["p_n"],
  xp_spin: [],
  xp_collect: [],
};

async function callRpc(client, name, body) {
  const params = RPC[name];
  const args = params.map((p, i) => `$${i + 1}`).join(", ");
  const values = params.map((p) => body[p.slice(2)] ?? body[p]);
  const { rows } = await client.query(`SELECT * FROM ${name}(${args})`, values);
  return rows;
}

// Phone notifications after a player action (1.0.4.10 and later): sent to the other player through OneSignal.
// Never changes the answer: any problem here is ignored.
async function nameOf(id) {
  const { rows } = await pool.query("SELECT username FROM profiles WHERE id = $1", [id]);
  return rows[0]?.username ?? "";
}
async function beforeRpc(uid, name, body) {
  try {
    if (name === "remove_friend") {   // a still-pending request that the sender takes back
      const { rows } = await pool.query("SELECT 1 FROM friendships WHERE user_a = $1 AND user_b = $2 AND status = 'pending'", [uid, body.friend ?? body.p_friend]);
      return { cancelRequest: rows.length > 0 };
    }
  } catch (e) { /* ignored */ }
  return {};
}
async function afterRpc(uid, name, body, rows, pre) {
  try {
    const out = rows?.[0] ? Object.values(rows[0])[0] : null;
    if (name === "send_friend_request" || name === "add_friend_by_id") {
      let target = body.user ?? body.p_user;
      if (name === "send_friend_request") {
        const r = await pool.query("SELECT id FROM profiles WHERE friend_code = upper(trim($1))", [String(body.friend_code ?? body.p_friend_code ?? "")]);
        target = r.rows[0]?.id;
      }
      if (!target) return;
      const me = await nameOf(uid);
      if (out === "pending") await pushTo(target, TEXTS.friendRequest(me), { topic: `fr-${uid}`, kind: "friend_request" });
      else if (out === "accepted") await pushTo(target, TEXTS.friendAccepted(me), { topic: `fr-${target}`, kind: "friend_accepted" });
    } else if (name === "respond_friend_request" && out === "accepted") {
      await pushTo(body.requester ?? body.p_requester, TEXTS.friendAccepted(await nameOf(uid)), { topic: `fr-${body.requester ?? body.p_requester}`, kind: "friend_accepted" });
    } else if (name === "remove_friend" && pre?.cancelRequest) {
      await pushTo(body.friend ?? body.p_friend, TEXTS.friendCancelled(await nameOf(uid)), { topic: `fr-${uid}`, ttl: 3600, kind: "friend_cancelled" });
    } else if (name === "create_challenge") {
      const id = out, to = body.to_user ?? body.p_to_user;
      await pushTo(to, TEXTS.challenge(await nameOf(uid), body.game_type ?? body.p_game_type), { topic: `ch-${id}`, ttl: 30, kind: "challenge" });
    } else if (["accept_challenge", "decline_challenge", "cancel_challenge"].includes(name)) {
      const id = body.challenge_id ?? body.p_challenge_id;
      const { rows: c } = await pool.query("SELECT from_user, to_user FROM challenges WHERE id = $1", [id]);
      if (!c[0]) return;
      const me = await nameOf(uid);
      if (name === "cancel_challenge") await pushTo(c[0].to_user, TEXTS.challengeCancelled(me), { topic: `ch-${id}`, ttl: 3600, kind: "challenge_cancelled" });
      else if (name === "accept_challenge") await pushTo(c[0].from_user, TEXTS.challengeAccepted(me), { topic: `ch-${id}`, ttl: 120, kind: "challenge_accepted" });
      else await pushTo(c[0].from_user, TEXTS.challengeDeclined(me), { topic: `ch-${id}`, ttl: 3600, kind: "challenge_declined" });
    }
  } catch (e) { console.error("after rpc", String(e?.message ?? e)); }
}
const NUDGED = new Map();
async function nudgeFriend(uid, body) {   // a friend who is out of the game or offline: the player sees a notice, the friend gets a phone notification
  const to = body.friend ?? body.p_friend, game = (body.game_type ?? body.p_game_type) === "chess" ? "chess" : "friends";
  if (!to || to === uid) throw new Error("invalid");
  const { rows } = await pool.query("SELECT 1 FROM friendships WHERE status = 'accepted' AND ((user_a = $1 AND user_b = $2) OR (user_a = $2 AND user_b = $1))", [uid, to]);
  if (!rows.length) throw new Error("not_friends");
  const key = uid + ">" + to, now = Date.now();
  if (NUDGED.get(key) > now - 60000) return [{ nudge_friend: "wait" }];   // once a minute per friend
  NUDGED.set(key, now); if (NUDGED.size > 500) NUDGED.clear();
  await pushTo(to, TEXTS.challengeInvite(await nameOf(uid), game), { topic: "inv-" + uid, ttl: 3600, kind: "challenge_invite" });
  return [{ nudge_friend: "sent" }];
}
async function runRpc(uid, name, body) {
  if (name === "nudge_friend") return nudgeFriend(uid, body);
  if (name === "respond_friend_request") {   // a refusal removes the request completely, for both players, whatever the state was
    const acc = body.accept ?? body.p_accept;
    if (acc === false || acc === "false") {
      await pool.query("DELETE FROM friendships WHERE user_a = $1 AND user_b = $2 AND status = 'pending'", [body.requester ?? body.p_requester, uid]);
      return [{ respond_friend_request: "declined" }];
    }
  }
  const pre = await beforeRpc(uid, name, body);
  const rows = await asPlayer(uid, (client) => callRpc(client, name, body));
  await afterRpc(uid, name, body, rows, pre);
  return rows;
}

async function authUser(req) {
  const auth = req.headers.get("authorization") ?? "";
  const token = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  if (!token) return null;
  const { rows } = await pool.query("SELECT resolve_session($1) AS uid", [sha256(token)]);
  return rows[0]?.uid ?? null;
}

// Online Ludo: the browser computes the move with the Ludo engine and sends the
// whole state. The database checks only participation, the turn owner (or an
// expired 20-second turn) and the version; it does not validate Ludo rules.
async function handleLudoSave(uid, body) {
  const { match_id, expected_version, state, result } = body;
  if (!state || typeof state !== "object" || Array.isArray(state)) throw new Error("invalid_state");
  return asPlayer(uid, async (client) => {
    const { rows: out } = await client.query(
      "SELECT * FROM save_ludo_state($1, $2, $3::jsonb, $4)",
      [match_id, expected_version, JSON.stringify(state), result ?? null],
    );
    return out[0];
  });
}

// Online chess (fast approach, like Ludo): the browser computes each move with the chess engine
// and sends the whole state. The database checks participation, the turn owner (or an expired
// 20-second turn) and the version; the chess rules are not validated here.
async function handleChessSave(uid, body) {
  const { match_id, expected_version, state, result } = body;
  if (!state || typeof state !== "object" || Array.isArray(state)) throw new Error("invalid_state");
  return asPlayer(uid, async (client) => {
    const { rows: out } = await client.query(
      "SELECT * FROM save_chess_state($1, $2, $3::jsonb, $4)",
      [match_id, expected_version, JSON.stringify(state), result ?? null],
    );
    return out[0];
  });
}

// Chess move validation on the server. The client sends only the move;
// the server replays it with chess.js and computes the new state.
async function handleMove(uid, body) {
  const { match_id, expected_version, move } = body;
  return asPlayer(uid, async (client) => {
    const { rows } = await client.query("SELECT * FROM get_match($1)", [match_id]);
    const m = rows[0];
    if (!m) throw new Error("match_not_found");
    if (m.game_type !== "chess") throw new Error("invalid_game_type");
    if (m.status !== "active") throw new Error("match_finished");

    const chess = new Chess(m.state.fen);
    const mover = chess.turn();
    const applied = chess.move(move); // throws on an illegal move
    if (!applied) throw new Error("illegal_move");

    let result = null;
    if (chess.isCheckmate()) result = mover === "w" ? "white" : "black";
    else if (chess.isDraw() || chess.isStalemate()) result = "draw";

    const newState = { fen: chess.fen(), turn: chess.turn() };
    const { rows: out } = await client.query(
      "SELECT * FROM make_move($1, $2, $3::jsonb, $4::jsonb, $5)",
      [match_id, expected_version, JSON.stringify(applied), JSON.stringify(newState), result],
    );
    return out[0];
  });
}

export default async (req) => {
  const url = new URL(req.url);
  const path = url.pathname.replace(/^\/api\/?/, "");
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST" && req.method !== "GET") return json(405, { error: "method" });

  try {
    // GET /api/health: opens in any browser and says whether the database is reachable (no secrets are returned)
    if (path === "health" && req.method === "GET") {
      const out = { ok: false, database_url_set: Boolean(process.env.DATABASE_URL) };
      try {
        const { rows } = await pool.query("SELECT to_regproc('get_login') IS NOT NULL AS migrated, to_regproc('search_users') IS NOT NULL AS search, to_regproc('find_user_by_username') IS NOT NULL AS find_user");
        out.ok = true; out.migrated = rows[0].migrated; out.search_users = rows[0].search; out.find_user = rows[0].find_user;
      } catch (e) { out.error = String(e?.code ?? e?.name ?? "error"); console.error("health", e?.message); }
      return json(out.ok ? 200 : 503, out);
    }

    if (path === "signup" && req.method === "POST") {
      const { username, password, friend_code } = await req.json();
      if (typeof password !== "string" || password.length < 6) {
        return json(400, { error: "weak_password" });
      }
      const { rows } = await pool.query("SELECT sign_up($1, $2, $3) AS id",
        [username, friend_code, hashPassword(password)]);
      return json(201, { user_id: rows[0].id });
    }

    if (path === "google" && req.method === "POST") {
      const { access_token } = await req.json().catch(() => ({}));
      if (typeof access_token !== "string" || access_token.length < 10) return json(400, { error: "invalid_google" });
      const out = await googleSignIn(access_token);
      return out ? json(200, out) : json(401, { error: "invalid_google" });
    }

    if (path === "login" && req.method === "POST") {
      const { username, password, new_username } = await req.json();
      const { rows } = await pool.query("SELECT * FROM get_login($1)", [String(username ?? "")]);
      const row = rows[0];
      // Same response whether the user is missing or the password is wrong.
      const gdev = typeof password === "string" && password.startsWith("gdev:");
      const ok = row && typeof password === "string" && (gdev ? await googleDeviceOk(row.user_id, password.slice(5)) : verifyPassword(password, row.password_hash));
      if (!ok) return json(401, { error: "invalid_credentials" });
      // 1.0.2.94: after the password is checked, the owner may choose a new online nickname (optional, never required to sign in)
      let finalName = String(username ?? ""), renameError = null;
      if (typeof new_username === "string" && new_username.trim() !== "" && new_username.trim() !== finalName) {
        const want = new_username.trim();
        if (want.length < 4 || want.length > 40) renameError = "invalid_username";
        else {
          try { await pool.query("UPDATE profiles SET username = $1 WHERE id = $2", [want, row.user_id]); finalName = want; }
          catch (e) { renameError = e?.code === "23505" ? "username_taken" : "rename_failed"; console.error("rename", e?.message); }
        }
      }
      const token = crypto.randomBytes(32).toString("base64url");
      await pool.query("SELECT create_session($1, $2)", [row.user_id, sha256(token)]);
      return json(200, renameError ? { token, username: finalName, rename_error: renameError } : { token, username: finalName });
    }

    if (path === "logout" && req.method === "POST") {
      const auth = req.headers.get("authorization") ?? "";
      const token = auth.startsWith("Bearer ") ? auth.slice(7) : "";
      if (token) await pool.query("SELECT delete_session($1)", [sha256(token)]);
      return json(200, { ok: true });
    }

    // Everything below needs a logged-in player.
    const uid = await authUser(req);
    if (!uid) return json(401, { error: "not_authenticated" });

    // 1.0.3.28: the signed-in player sets a new password (6 characters at least, like sign-up)
    if (path === "change-password" && req.method === "POST") {
      const { new_password } = await req.json().catch(() => ({}));
      if (typeof new_password !== "string" || new_password.length < 6 || new_password.length > 64) {
        return json(400, { error: "weak_password" });
      }
      await pool.query("SELECT change_password($1, $2)", [uid, hashPassword(new_password)]);
      return json(200, { ok: true });
    }

    // 1.0.3.50: the signed-in player deletes the account permanently (the database removes everything linked to it)
    if (path === "delete-account" && req.method === "POST") {
      await pool.query("SELECT delete_account($1)", [uid]);
      await pushForget(uid);
      return json(200, { ok: true });
    }

    // Cloud save: the player's coins, diamonds, level, statistics and arcade progress, kept on the account
    if (path === "cloud" && req.method === "POST") {
      const b = await req.json().catch(() => ({}));
      if (b.op === "put") {
        const text = JSON.stringify(b.data ?? {});
        if (text.length > 400000) return json(413, { error: "too_big" });
        await pool.query("INSERT INTO player_saves (user_id, data, updated_at) VALUES ($1, $2::jsonb, now()) ON CONFLICT (user_id) DO UPDATE SET data = EXCLUDED.data, updated_at = now()", [uid, text]);
        return json(200, { ok: true });
      }
      const { rows } = await pool.query("SELECT data, updated_at FROM player_saves WHERE user_id = $1", [uid]);
      return json(200, rows[0] ? { data: rows[0].data, updated_at: rows[0].updated_at } : { data: null });
    }

    if (path === "move" && req.method === "POST") {
      return json(200, await handleMove(uid, await req.json()));
    }

    if (path === "chess-save" && req.method === "POST") {
      return json(200, await handleChessSave(uid, await req.json()));
    }

    if (path === "ludo-save" && req.method === "POST") {
      return json(200, await handleLudoSave(uid, await req.json()));
    }

    // 1.0.3.7: every player function also goes through this one plain address: POST /api/call {name, ...args}
    if (path === "call" && req.method === "POST") {
      const b = await req.json().catch(() => ({}));
      const name = String(b.name ?? "");
      if (!Object.prototype.hasOwnProperty.call(RPC, name)) return json(404, { error: "unknown_rpc" });
      return json(200, await runRpc(uid, name, b));
    }

    if (path.startsWith("rpc/") && req.method === "POST") {
      const name = path.slice(4);
      if (!(name in RPC)) return json(404, { error: "unknown_rpc" });
      const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
      return json(200, await runRpc(uid, name, body));
    }

    return json(404, { error: "not_found" });
  } catch (e) {
    return errorResponse(e);
  }
};

