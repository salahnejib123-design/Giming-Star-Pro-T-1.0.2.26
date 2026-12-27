# Master Ludo parameters

| Item | Value |
|---|---|
| Account name / password / online nickname | up to 20 characters each |
| XP | 10 x games + 30 x wins + 3 x captured pieces + sixes + XP site bonus |
| Level | 1 + floor(sqrt(XP / 40)); level starts at 40 x (level-1)^2 XP |
| Coins in play | 20 per captured piece, 20 per win, 50 per new level |
| Daily reward | 30 coins, +10 per consecutive day, 90 on day 7, then restarts |
| Hint price | 30 coins; hint packs 5 for 40, 15 for 100, 40 for 220 coins; diamond packs 10 for 40, 30 for 100 diamonds |
| Diamonds | balance up to 500 |
| Online forfeit | opponent silent for 66 s (6 s then a 60 s countdown), or never joined within that time |
| Game speed | normal by default (slow, normal, fast available) |
| Languages | Arabic, English, French |

## Shop (coins)
Chess pieces: pawn 120, knight 260, bishop 260, rook 300, queen 480, king 650.
Special shapes: star 350, heart 400, bolt 500, shield 550, diamond 650, crown 900.
Diamond shapes: moon 60, flame 90, clover 120, gem 180, golden hexagon 250.
Free: classic pawn, glossy ball, cone.

## XP site (https://master-ludo-w-seven.vercel.app/xp/), day = UTC day
| Item | Value |
|---|---|
| Quiz | bank of 40 questions (ids 1-40) plus server-made multiplication questions (ids from 1000: 1000 + a*100 + b); 10 + 5 chosen per player per day, 5 per round, 20 seconds each |
| True or false | bank of 30 statements (ids 101-130); 10 chosen per player per day |
| Right answer | 10 XP + 5 coins; at most 20 rewarded right answers a day |
| Every 5th right answer of the day | 2 diamonds |
| Guess the number | 1-20, 4 tries, once a day; win = 20 XP + 15 coins + 1 diamond |
| Diamond cap from the site | 10 a day |
| Wheel | twice a day; slots 0 to 7: 20 coins (30%), 50 coins (22%), 100 coins (12%), 30 XP (16%), 1 diamond (10%), 2 diamonds (5%), free piece moon/flame/clover (2%), 60 XP (3%) |
| Owned free piece | converted to 100 coins |

Questions already seen are not repeated until the bank is used up (table `xp_hist`). Migration: `0031_xp_rotating_questions.sql`.
