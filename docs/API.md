# Master Ludo API

All player calls go to one address: `POST https://master-ludo-w-seven.vercel.app/api/call` with a JSON body `{ "name": "<function>", ...arguments }` and the header `Authorization: Bearer <token>`.
The server (`server/api.mjs`) checks the function name against a fixed list, runs it inside a transaction as the restricted database role `ludo_app` with `app.user_id` set, and the SQL function (SECURITY DEFINER, using `require_uid()`) decides what the player may do.

## Other endpoints
- Account: sign up, log in, log out, change password, delete account, Google sign-in (`google`), cloud save (`cloud`, `op` = `get` or `put`).
- Push notifications: handled by `server/push.mjs` through OneSignal.

## Player functions (name, ordered arguments)
| Function | Arguments |
|---|---|
| `heartbeat` | — |
| `leaderboard` | `p_query`, `p_offset`, `p_limit` |
| `join_random_queue` | `p_game_type` |
| `leave_random_queue` | — |
| `get_my_profile` | — |
| `find_user_by_username` | `p_username` |
| `search_users` | `p_query` |
| `add_friend_by_id` | `p_user` |
| `send_friend_request` | `p_friend_code` |
| `respond_friend_request` | `p_requester`, `p_accept` |
| `remove_friend` | `p_friend` |
| `list_friends` | — |
| `create_challenge` | `p_to_user`, `p_game_type`, `p_robots`, `p_diff` |
| `accept_challenge` | `p_challenge_id` |
| `decline_challenge` | `p_challenge_id` |
| `cancel_challenge` | `p_challenge_id` |
| `list_my_challenges` | — |
| `nudge_friend` | `p_friend`, `p_game_type` |
| `get_match` | `p_match_id` |
| `match_players` | `p_match_id` |
| `resign_match` | `p_match_id` |
| `claim_forfeit` | `p_match_id` |
| `opp_seen` | `p_match_id` |
| `match_ping` | `p_match_id` |
| `send_chat` | `p_match_id`, `p_kind`, `p_body` |
| `get_chat` | `p_match_id`, `p_after` |
| `report_chat` | `p_match_id` |
| `send_emote` | `p_match_id`, `p_emoji` |
| `get_emotes` | `p_match_id`, `p_after` |
| `set_my_email` | `p_email` |
| `list_my_matches` | — |
| `xp_state` | — |
| `xp_answer` | `p_qid`, `p_choice` |
| `xp_guess` | `p_n` |
| `xp_spin` | — |
| `xp_collect` | — |

## XP site functions
- `xp_state()`: today's progress, waiting rewards.
- `xp_answer(p_qid, p_choice)`: answer one question; returns `ok`, `right_ans`, `coins`, `dia`, `xp`, `capped`.
- `xp_guess(p_n)`: guess the secret number (1 to 20, 4 tries per day); returns `res` (`up`, `down`, `win`, `lose`, `over`).
- `xp_spin()`: one spin per day; returns `slot` (0 to 7), `coins`, `dia`, `xp`, `skin`.
- `xp_collect()`: the game takes every waiting reward (coins, diamonds, XP, piece skins).
