# Master Ludo architecture

Master Ludo is a Progressive Web App: Ludo, chess and an arcade of 12 games, online play, ranking, shop, coins and diamonds, plus a white rewards site (XP).

## Files
| Path | Role |
|---|---|
| `index.html` | the whole app: screens, styles, game logic, languages (ar, en, fr) |
| `sw.js` | offline cache; only the root page replaces the saved game page |
| `manifest.webmanifest` | install data and icons |
| `xp/index.html` | XP rewards site (quiz, true or false, guess the number, spin wheel) |
| `about.html`, `how-to-play.html`, `privacy.html`, `terms.html` | public pages (built by `scripts/build-about.py` and `scripts/build-legal.py` from `llms.txt`) |
| `llms.txt` | single source of the public description (append only); copied to `llms-full.txt` and `README.md` |
| `server/api.mjs`, `server/push.mjs`, `api/[...path].mjs` | online service and notifications on Vercel |
| `database/migrations/0001..0030` | Supabase Postgres, run each file once, in order |
| `assets/logo2.webp`, `assets/logo.png` | the logo used everywhere; icons `icon-*.png`, `favicon*`, `apple-touch-icon.png`, `og-*.jpg` are made from it |
| `assets/bg-main.webp`, `assets/bg-board.webp` | background of all screens (bg-main) and of the Ludo and chess boards (bg-board) |
| `assets/shop`, `assets/menu`, `assets/arcade`, `assets/creatures` | artwork |

## How rewards from the XP site reach the game
1. The site calls `xp_answer`, `xp_guess` or `xp_spin`; the server decides the prize and stores it in `xp_grants`.
2. When the game opens or comes back to the front it calls `xp_collect`, adds coins, diamonds, XP (`xpb` in the saved statistics) and piece skins to the local wallet, and shows a message.
3. The online ranking (`leaderboard`) adds the XP from `xp_grants`.

## Data stored on the device (localStorage)
`gs_session` (current account), `gs_online_token`, `gs_wallet_<user>` (coins, diamonds, owned pieces), `gs_stats_<user>` (games, wins, captures, sixes, xpb), `gs_settings`, `gs_avatar`.

## Online service
One address `/api/call` for player functions (see `API.md`). Rows are protected by Row Level Security; the app role cannot read other tables directly.

## Identity
Name: Master Ludo (ماستر لودو). Logo: blue pawn with a gold crown, a die and a four-colour Ludo board with a LUDO ribbon.
