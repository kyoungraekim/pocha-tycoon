# Pocha Tycoon: God of Drinking Games

An on-chain tavern management game with a bounce-timing serving mini-game, built as a Gno.land realm for the Gnome Tavern Hackathon.

**▶ Play the browser demo:** https://muse.ai/s/sulgeimyi-sin-k-drinking-game-xuk6xnmlxlfxyt8/pGGfhe81Rau9G72NqaE3ImSWzyyNwLoRsQLjoLE81jk

**⛓ On-chain realm (Onyx testnet):** `gno.land/r/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/tavern` — deployed 2026-12-05 at height 1631389, TX `DJRl1nNaK7totdNacvtQuBkQO4wgMp1bbGp492vI9Xg=`. The package is submitted and awaiting approver enablement on Onyx; the demo plays in simulation mode until activation, then the same client connects via the Adena wallet for real transactions.

Run a Korean street tavern (pojangmacha), brew and serve drinks on block-height timers, outplay your customers at classic Korean party games, and grow one street stall into a 30-store franchise — while chasing the stamps in a vanished champion's ledger. Every core rule is enforced by a single Gno.land realm; there is no game server.

## Korean social gaming culture, on-chain

Pocha Tycoon is built around a piece of Korean everyday culture that global audiences are increasingly curious about: the *pojangmacha* night out. In Korea, a pocha is where friends and coworkers gather under an orange tent for street food, drinks, and — inevitably — drinking games. These table games are social rituals: quick to learn, loud, funny, and designed so everyone at the table plays. Pocha Tycoon digitizes that ritual as verifiable on-chain party games:

- **31 Game** (베스킨라빈스31) — count to 31; whoever says 31 loses
- **369** — clap on numbers containing 3, 6, or 9
- **Up-Down** — guess the hidden number, solo or against rivals
- **아파트 (Apartment)** — stack hands and hit the target floor
- **훈민정음 (Hunminjeongeum)** — a Korean initial-sound word game, backed by a 323-word dictionary stored on-chain
- **딸기게임 (Strawberry Game)** — a rhythm-and-count party classic

Around the games sits the rest of the pocha: brewing and serving Korean tavern drinks, mixing 소맥 (soju-beer) and fruit soju in a cocktail lab, regulars who return every night, rainy-day rushes, and neighborhoods that grow from an alley stall to a luxury pocha. The presentation is in 8 languages (English by default; 한국어, 日本語, 中文, Русский, Türkçe, Tiếng Việt, Bahasa Indonesia), each with its own native word game and in-game explanations of every Korean game, so players who know K-culture through music, drama, or food can learn the table games the way a friend would teach them. The game is fictional and comic throughout — penalties are in-game meters, and no real drinking is required or encouraged.

## Screenshots

![The tavern interior](assets/thumbnails/01-tavern-interior.png)
![BOUNCE serving mini-game](assets/thumbnails/02-bounce-serve.png)
![The brewery](assets/thumbnails/03-brewery.png)
![Seasonal leaderboard](assets/thumbnails/04-leaderboard.png)

Fresh captures from the current demo (first-night onboarding, story
ledger, 3D tavern view, premium shop, gacha) are in
`assets/screenshots/` — see `docs/demo-script.md` for the shot list.

![First night onboarding](assets/screenshots/01-first-night.png)
![Story: The Missing Champion's Ledger](assets/screenshots/07-story-ledger.png)
![Premium GNOT shop](assets/screenshots/09-premium-shop.png)
![3D tavern view](assets/screenshots/12-3d-view.png)

All character portraits, item art, and background art in this
repository were AI-generated for this project; no third-party
artwork, photography, or trademarked characters are used. Game
names for traditional Korean party games are used descriptively.

**A note on theme:** Pocha Tycoon is a fictional, comic management
game. All characters are fictional adults, all penalties are
in-game meters (취기), and no real drinking is required, rewarded,
or encouraged anywhere in the game.

Character portraits (the keeper and the four Chug Duel rivals) are in
`assets/characters/`; pojangmacha-themed art for the companion client
is in `assets/sulgame-art/`.

## Repository layout

| Path | Contents |
| --- | --- |
| `realm/` | The deployed v1 Gno realm: `tavern.gno` (game logic), `tavern_test.gno` (72 tests), `gnomod.toml` |
| `realm-v2/` | The v2 security-hardening realm (commit-reveal outcomes, caller-context checks, slot removal, attendance gacha): `tavern.gno`, `tavern_test.gno` (73 tests), `gnomod.toml` for `tavern/v2`. Implemented and test-verified; deploys after v1 activation + smoke test |
| `CHANGELOG.md` | Release notes, including the v2 security fixes and residual risks |
| `docs/` | `GAME_MANUAL.md` (player manual), `game-design.md` (full design + balance), `demo-script.md` (demo video script) |
| `assets/` | Thumbnails, character portraits, and client art |
| `p/nt/` | Vendored `avl` and `testutils` packages (upstream: gnolang/gno `p/nt`, notices retained in-file) so `gno test` runs offline; on Onyx these resolve from the chain's package set |
| `DEPLOY.md` | Step-by-step Onyx deployment and hackathon submission guide |
| `ROADMAP_PLEDGE.md` | Post-hackathon development pledges (mainnet plan, update cadence, fairness commitments) |

> **Module path:** `realm/gnomod.toml` carries the deployed package
> path `gno.land/r/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/tavern`, so
> `gno test ./realm` runs as-is. To deploy your own copy, substitute
> your own `g1...` address (Gno only accepts user packages under a
> valid address namespace):
>
> ```sh
> sed -i 's/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/g1YOURADDRESS/' realm/gnomod.toml
> ```

## How to play

1. **Open your tavern.** In the browser demo, tap **Open your pocha** (or connect the Adena wallet once the realm is enabled) and start your tavern with 180 coins.
2. **Brew a batch.** Choose a recipe and commit ingredients. Brewing progresses with block height; collect the batch when it is ready.
3. **Take an order.** Match an arriving customer's request with a drink in your stock.
4. **Time the bounce.** Aim your serving action at the target window. Accurate serves build combos and improve your score; missed windows break the streak.
5. **Grow the business.** Spend earnings on upgrades, complete quests, and compete for a place on the leaderboard.
6. **Build a chain.** Win games against your customers, save up, and open chain stores (체인점) — up to 30. Stores pay daily passive income, and richer crowds (students → workers → celebrities → chaebols) pay higher prices. Beat rival shop owners in duels to unlock new districts.
7. **Follow the ledger.** A regular named Deok-su leaves behind the ledger of a vanished drinking-game champion. Win map stages to collect stamps, open stores to create venues, and beat rivals to gather the people who can revive the lost championship.

## What's on-chain (v1) vs. in the browser demo

Honesty about scope matters, so here is the exact split:

| Layer | Contents |
| --- | --- |
| **Realm v1 (deployed on Onyx)** | Tavern economy (register, ingredients, brewing on block timers, BOUNCE serving, upgrades, quests, rescue grant), chain stores 1→30 with passive income and district gates, Chug Duel, casino corner (slots/dice/high-low with published odds), six Korean party games (BR31, Up-Down, 369, 아파트, 훈민정음 with a 323-word on-chain dictionary, 딸기게임), season leaderboard, gnoweb rendering. 35 exported functions, 72/72 unit tests, 363 local-chain live checks. |
| **Browser demo (playable now)** | The full presentation of the same loop plus: first-night onboarding, the story campaign ("The Missing Champion's Ledger", 5 seasons / 12 chapters), rival boss battles, drinking-game RPG stats, district occupancy, choice events, regular-customer bonds, customer & recipe codexes, staff hiring, the national pocha tournament, generational succession, cocktail lab, Survival mode, premium GNOT shop (simulated testnet balance), character select & outfits, a Three.js 3D tavern view, 8 languages, and Adena wallet wiring that switches to real realm transactions on activation. The demo also carries the latest economy layer: table expansion & turnover, big-eater customers, attendance-based gacha, and the season prize-pool structure (see [Economy & rewards](#economy--rewards-design)). The slot machine has been removed from the demo — it duplicated the gacha's role. |
| **Realm v2 (implemented in `realm-v2/`, deploys post-activation)** | The security hardening listed under [Security & v2 roadmap](#security--v2-roadmap): commit-reveal outcomes with entropy checkpoints for serving, duels, dice, high-low, and all party games; caller-context identity checks; slot-machine logic removed; commit-reveal attendance gacha on-chain. 73/73 unit tests pass. Deployed at `tavern/v2` with fresh approver enablement, after v1 is smoke-tested live. On-chain `BuyItem` premium purchases with fee-split/prize-pool settlement, `MixCocktail`, and `PlaySurvival` remain planned for a later release on top of this hardening. |

## Game systems

| System | What it does |
| --- | --- |
| **Brewing** | Turn ingredients into drinks. Recipes define ingredient costs and brewing durations measured in blocks. |
| **Bounce serving and combos** | Time serves against block-derived targets. Consecutive accurate serves build a combo; a miss resets it. Combo milestones pay bonus coins at streaks of 5/10/20, and past combo 10 the target zone narrows. |
| **Customers** | Fulfill drink orders before their patience runs out. Customer requests guide what to brew and keep in stock. |
| **VIP customers** | About 10% of arrivals are VIPs: they want one specific drink, pay 3× its price, wait half as long, and a Perfect serve on a VIP adds +2 combo. |
| **Golden Hour** | For 180 blocks every 1,800, tips are doubled for rounds opened in the window. |
| **Today's Special** | One drink per game day earns +50% of its menu price per sale. |
| **Chug Duel** | Speed-drinking versus against rival gnomes: submit your tap count within a plausible cap and beat the rival's block-derived score. |
| **Games corner** | Gnome Dice and High-Low Cards — casual side games for in-game coins, each with a documented house edge. (Realm v1 also contains Lucky Barrel Slots; the slot machine was removed from the browser demo because it duplicated the attendance gacha's role, and its logic is scheduled for removal in realm v2 — see [Security & v2 roadmap](#security--v2-roadmap).) |
| **Tables & turnover** *(demo)* | Start with 2 tables (4 seats each) and buy up to 6; upgrade tables to 6 seats. Each table runs its own customer cycle (order → serve → eat → leave) with a visible patience bar; faster serving raises turnover, and turnover feeds daily settlement bonuses and reputation. A GNOT turnover-boost item exists in the premium shop. |
| **Big-eater customers** *(demo)* | Rare guests who order 3–5 rounds in a row, stack plates visibly, and pay roughly 3× the usual ticket. A timed "eating contest" event (90 seconds) pays bonus coins and fame. Big eaters slow table turnover but raise the average bill, so serving priority becomes a real decision. Registered in the customer codex as a rare entry. |
| **Party games (AI 포차)** | 31 Game (played in Korea as 베스킨라빈스31), Up-Down, 369, 아파트 (Apartment), 훈민정음 (initial-word game), and 딸기게임 (Strawberry) against AI rivals with distinct personalities. Losing raises your 취기 (drunkenness); at 5 you must rest. |
| **Chain stores (체인점)** | Open up to 30 stores (cost 200 × n^1.6 coins, season-score reputation gate). Stores pay passive daily income; stores 5/10/20/30 require beating rival shop owners in duels. |
| **Customer tiers** | Your crowd upgrades with the chain: 학생 ×1.0 prices → 직장인 ×1.5 → 연예인 ×2.5 → 재벌 ×4.0, with less patience and more VIPs at higher tiers. |
| **Upgrades** | Reinvest tavern earnings in brewing capacity, storage, and service improvements. |
| **Quests** | Complete objectives such as brewing batches, serving customers, and reaching combo milestones to earn rewards. |
| **Leaderboard** | Compare scores recorded by the realm, using the same scoring rules for every player. |
| **Story: The Missing Champion's Ledger** *(demo)* | On your first night, a regular leaves an old championship ledger — the winner's name erased, only the stamps of the taverns that hosted it remain. Five seasons and twelve chapters tie every system into one story: map-stage wins earn stamps, store openings create venues, rival victories recruit the people who can revive the championship. Chapters play in order with opening/result scenes; the first settlement branches on profit or loss; Deok-su returns as a customer whose order opens his bond story; opening store #3 brings Minsu back as the first regional tournament entrant. |
| **Long-term systems** *(demo)* | Drinking-game RPG stats (each game trains a stat: 369→focus, BR31→strategy, strawberry→reflex…), district occupancy across 8 neighborhoods with Lv.1 alley stall → Lv.6 luxury pocha tiers, 20 choice events with lasting effects, 8 regulars with bond episodes, customer & recipe codexes, 5 hireable staff, a 7-day national pocha tournament, and generational succession that carries codexes, bonds, and honors into a new season. |
| **Premium GNOT shop** *(demo; on-chain in v2)* | 27 items in 5 categories — rare ingredients, premium drinks, outfits, interior themes that visibly restyle the tavern, and impact items (VIP invitations, fame boosts). The demo simulates purchases with a testnet balance; v2 settles them on-chain via `BuyItem`. In-game GNOT fees split 30% to the developer and 70% to the season prize pool (see [Economy & rewards](#economy--rewards-design)). |
| **Season prize pool** *(design; settlement in v2)* | Funded by the 70% fee share. Distribution is modeled on the Gnome Tavern hackathon itself: 1st place 20%, 2nd place 10%, ranks 3–16 share the remainder equally (Builder-Award style), plus a retention bonus for players who stay active across seasons. Skill-based only (season ranking); team-funded wallet activity is excluded from all usage counts. |
| **Attendance gacha** *(demo; on-chain in realm v2)* | A fun element, deliberately separated from money: tickets are earned only by attendance — days with on-chain activity (realm transactions such as serving, brewing, or duels) — with a 7-day streak granting 1 ticket and a 30-day streak granting 5. Tickets can never be bought with GNOT or cash. Prizes are growth rewards only — in the demo, EXP boosts, stat-up tickets, brewing/serving speed boosts, staff level-up materials, a legendary outfit package; in realm v2, in-game coins (5/15/40/100/250) — across 5 tiers with published probabilities, drawn by commit-reveal. In-game rewards have no cash value. |
| **Presentation** *(demo)* | Character select with renameable keeper (main: Arin), outfit shop, stage backgrounds that grow with your tavern, a Three.js 3D tavern view with customers and order bubbles, Web Audio sound effects and celebration/feedback effects (confetti, streaks, record cards), and 8 languages (English default) at full string parity — 390 keys in every language, each with its own word game and rule explanations. |

## Economy & rewards design

The economy is designed so that money follows skill and attendance, never paid chance:

- **Fee split.** In-game GNOT fees (premium shop purchases and similar) split **30% to the developer** and **70% to the season prize pool**. The split is displayed in the client, and v2 settles it on-chain.
- **Prize pool (skill-based).** At season end the pool pays out by final season ranking, modeled on the Gnome Tavern hackathon's own prize structure: **1st place 20%, 2nd place 10%, ranks 3–16 share the remaining 70% equally** (Builder-Award style). A separate **retention bonus** rewards players who remain active across consecutive seasons, mirroring the hackathon's Builder Retention idea. Team-funded wallet activity is excluded from every usage metric, so the pool cannot be farmed by the operator.
- **Gacha (fun only).** The gacha exists purely as a fun, growth-oriented element. Tickets come **only from attendance** — attendance counts days with on-chain activity (realm transactions such as serving, brewing, or duels), not mere logins: a 7-day streak grants 1 ticket and a 30-day streak grants 5. Tickets are **never purchasable with GNOT or cash; no GNOT is staked in the gacha**. Prizes are growth items (EXP boosts, stat-up tickets, brewing/serving speed boosts, staff level-up materials, a legendary outfit package) across **5 tiers with published probabilities**, and in-game items have **no cash value**. There are no paid random draws anywhere in the design. On-chain v2 will run draws with a commit-reveal scheme so results are verifiable after the fact.
- **Slot machine removed.** The demo previously included a slot machine; it was removed because it duplicated the gacha's role. Realm v1 still contains slot logic (documented below); v2 removes it as part of the hardening pass, before any real-money surface is attached.

## Game rules

Everything below is played for in-game coins that never leave the game.
The tavern loop, BOUNCE serving, Chug Duel, dice, and high-low
are original to this game (realm v1 also contains a slot machine,
removed from the demo and scheduled for v2 removal); 31 Game, Up-Down, 369, 아파트,
훈민정음, and 딸기게임 are classic Korean drinking games, played here
against AI gnomes for coins instead of drinks.

### The tavern loop

- **Goal:** grow your tavern's coins, upgrades, and seasonal score.
- **How a round works:** (1) Buy ingredients (barley 2, hops 2, honey 4,
  berries 3 coins). (2) Brew batches of 3 mugs — ale (30 blocks),
  mead (90, Brewery 2), berry wine (180, Brewery 3). (3) Customers
  arrive over time, each preferring a drink and leaving when their
  patience runs out. (4) Serve them with the BOUNCE mini-game below.
  (5) Spend earnings on tables, brewery, and reputation upgrades;
  finish daily quests and festival milestones.
- **Win/lose:** there is no elimination — you compete on the seasonal
  leaderboard (5 points per sale, bonuses for matched and accurate
  serves). A rescue grant keeps a broke tavern playable.
- **Example:** you start with 180 coins and 6 ale. A miner arrives;
  you serve ale (his preference) for 6 coins + tip + 1 preference
  bonus, then brew another batch with the barley and hops you bought.

### Chain stores (management)

- **Goal:** turn one street stall into a 30-store chain (체인점).
- **How it works:** `OpenStore()` opens the next store. Store *n*
  costs **200 × n^1.6 coins** (store 2 = 606, 5 = 2,627, 10 = 7,962,
  20 = 24,137, 30 = 46,177) and requires a season score of at least
  **50 × n**. Stores **5 / 10 / 20 / 30** are district-locked: beat
  rival shop owners 1 / 2 / 3 / 4 in Chug Duels first. Venue tiers:
  1 포장마차 (street stall) · 3 동네 술집 · 5 이자카야 · 10 감성
  주점 · 20 루프탑 바 · 30 프랜차이즈 본사.
- **Passive income:** every store beyond the first pays per game
  day by index (stores 2–3: 8/day, 4–5: 14, 6–10: 22, 11–20: 35,
  21–30: 55). `ClaimChainIncome()` collects whole days accrued,
  capped at 7 days — claim at least weekly. Opening a store settles
  pending income first.
- **Customer tiers:** your crowd upgrades with the chain — 학생
  (1–2 stores, prices ×1.0), 직장인 (3–5, ×1.5, patience ×0.9),
  연예인 (6–10, ×2.5, VIPs 15%), 재벌 (11+, ×4.0, patience ×0.8,
  VIPs 20%). The price multiplier applies to the drink price (and
  Today's Special) and stacks with the VIP 3×.
- **Example:** with 2 stores your chain earns 8 coins/day. Open
  store 3 for 1,160 coins (needs season score 150) and your crowd
  becomes 직장인: a Perfect ale serve that paid 13 coins now pays
  16, and the chain earns 16/day.

### BOUNCE serving

- **Goal:** slide each mug to a moving target as accurately as you can.
- **How a round works:** `OpenServe(customer, drink)` consumes a mug
  and opens a round. In blocks H+1..H+8 you call
  `ResolveServe(nonce, timing)` with timing 0–100. The target center
  moves 3 positions per block and is computed from block data.
- **Win/lose:** distance to the target grades the serve — Perfect
  (≤3, tip 6), Great (≤8, tip 4), Good (≤15, tip 2), Scrape (≤25,
  sale with no tip, combo resets), Spill (>25, no sale). Good-or-better
  builds your combo (tip multiplier up to ×2.00); milestones pay
  15/40/100 coins at combo 5/10/20. Past combo 10 the zone narrows,
  but Perfect never needs better than distance 1.
- **Rewards:** drink price + reputation bonus + tip + preference and
  festival bonuses. During **Golden Hour** (180 blocks every 1,800)
  tips double; **Today's Special** adds +50% of the (tier-scaled)
  menu price; **VIP** customers pay 3× price and a Perfect on a VIP
  adds +2 combo. Your **customer tier** (from chain stores) scales
  the price up to ×4.0 for 재벌 crowds.
- **Example:** a Perfect ale serve to a miner pays 6 (price) + 6 (tip)
  + 1 (preference) = 13 coins and starts your combo at 1.

### Chug Duel

- **Goal:** out-tap a rival gnome in a speed-drinking duel.
- **How a round works:** `StartDuel(rivalID)` opens the duel; within
  12 blocks you `ResolveDuel(taps)` with your tap count from the
  client mini-game. Taps are capped at 12 per elapsed block — the
  chain cannot verify physical taps, only that the count is plausible
  for the window. The rival's score (base pace 45–90 taps per 10
  blocks, ±10 variance) derives from block data.
- **Win/lose:** more taps than the rival wins; otherwise you lose.
- **Rewards:** 30/60/120/250 coins + season score by rival tier;
  losing pays 5 consolation coins. 300-block cooldown; beating a
  rival unlocks the next.
- **Example:** against Pip the Quick (pace ≈45), resolving at +10
  blocks with 70 taps beats any Pip roll (max 55) and pays 30 coins.

### Lucky Barrel Slots *(realm v1 only — removed from the demo, removal scheduled in v2)*

> The slot machine duplicated the attendance gacha's role, so it was
> removed from the browser demo. Realm v1 still contains this logic;
> v2 removes it together with the hardening below. The rules are
> documented here for completeness of the deployed v1 surface.

- **Goal:** spin three reels for matching tavern symbols.
- **How a round works:** `SpinSlots(bet)` (5/10/25 coins) consumes the
  bet; `ResolveSlots()` in blocks H+1..H+8 derives the symbols
  (empty barrel, mug, hops, honey, berry, gem, golden gnome wild).
- **Win/lose:** any pair pays 2×; triples pay mug 5×, hops 8×, honey
  12×, berry 20×, gem 50×; three golden gnomes pay 200×. Golden
  gnomes are wild and complete the best pair or triple.
- **Rewards:** payout = bet × multiplier. Expected return ≈93.6%.
  Gross winnings beyond 300 coins per day convert to season score.
- **Example:** bet 10, spin gem / gem / golden gnome → the wild
  completes a gem triple: 50× = 500 coins.

### Gnome Dice

- **Goal:** roll higher than the house gnome.
- **How a round works:** `RollDice(bet)` opens; `ResolveDice()` in
  blocks H+1..H+8 rolls your 2 dice against the rival's 2 dice **+1
  house die** (the documented house edge).
- **Win/lose:** higher total wins 2×; winning with doubles pays 4×; a
  tie refunds your bet; lower loses. Expected return ≈90.4%.
- **Example:** you roll 4+4=8, rival rolls 2+3+1=6 → doubles win:
  a 10-coin bet pays 40.

### High-Low Cards

- **Goal:** guess whether the next card (rank 1–13) is higher or lower.
- **How a round works:** `StartHighLow(bet)` shows a card.
  `GuessHighLow(true/false)` draws the next card; correct guesses
  build a streak, a wrong guess or a tie loses the pot.
  `CashOutHighLow()` pays bet × the ladder multiplier (needs streak
  ≥1): ×1.2 / 1.5 / 2 / 3 / 4.5 / 6.5 at streaks 1–6+.
- **Win/lose:** cash out to win; one wrong guess loses everything.
  Optimal-play expected return ≈91.3%.
- **Example:** card 3 → guess higher, draw 11 (streak 1) → guess
  lower, draw 5 (streak 2) → cash out a 10-coin bet for 15 coins.

### 31 Game (Korean drinking game, 베스킨라빈스31)

- **Goal:** don't be the one who says 31. Players alternate saying
  1–3 numbers in sequence (…28, 29, 30, 31); saying 31 loses.
- **How a round works:** `StartBR31(rivalID, bet)`, then
  `PlayBR31(count)` says the next 1–3 numbers; the AI rival replies
  in the same call, aiming for key numbers 2, 6, 10, …, 30 (landing
  on 30 forces the opponent to say 31), deviating by its personality
  mistake rate.
- **Win/lose:** the AI says 31 → you win 2× bet + season score
  (승부욕 pays a rematch bonus after your losses). You say 31 → lose
  the bet and gain 취기 +1.
- **Example:** count is 27. You say 3 numbers (28, 29, 30) — the AI
  must say 31 and loses.

### Up-Down (병뚜껑, Korean drinking game)

- **Goal:** find the hidden number from 1 to 50.
- **How a round works:** `StartUpDown(bet)` fixes the target under a
  commit hash stored on-chain. `GuessUpDown(n)` answers "up" (target
  is higher), "down", or correct. At most 8 guesses; the target is
  revealed and verified against the commit at the end. Honest note:
  on-chain state is public, so the commit proves the target never
  moved rather than keeping it secret — bets stay small and casual.
- **Win/lose:** correct within 8 guesses wins; otherwise you lose
  the bet and gain 취기 +1.
- **Rewards:** ≤3 guesses 5×, ≤5 guesses 3×, ≤7 guesses 2×, 8
  guesses 1× (stake back).
- **Example:** target 37. Guess 25 → "up"; guess 40 → "down"; guess
  37 → correct in 3 guesses: a 10-coin bet pays 50.

### 369 (Korean drinking game)

- **Goal:** survive the counting sequence. Numbers containing 3, 6,
  or 9 are clapped instead of spoken — once per such digit (33, 36,
  39, 63, 66, 69, 93, 96, 99 need two claps).
- **How a round works:** `Start369(bet)` starts at 1. `Play369(claps)`
  submits your clap count (0, 1, or 2) for the current number; the AI
  then handles the next number and may fumble by its personality
  mistake rate. Rivals rotate by match.
- **Win/lose:** a wrong clap loses the bet and adds 취기 +1. An AI
  fumble wins; surviving to 99 wins outright.
- **Rewards:** bet + 2 coins per 10 numbers survived, +50 bonus at
  50+, plus season score.
- **Example:** number 13 → clap once (the 3). Number 33 → clap twice.
  Number 10 → clap zero times and just say it.

### 아파트 (Apartment, Korean drinking game)

- **Goal:** don't let the target floor land on your hand. Everyone
  stacks two hands (you + 3 AI rivals = 8 hands); floors count up
  the stack cyclically, and whose hand is counted on the target
  floor loses.
- **How a round works:** `StartApartment(bet)` sets the stack.
  `ResolveApartment()` in blocks H+1..H+8 derives the shuffled
  stack order and the target floor (5–28) from the resolve block,
  then counts the floors.
- **Win/lose:** an AI hand is hit → you win **2× bet + 15 points**.
  Your hand is hit (or the window expires) → lose the bet, 취기 +1.
  You hold 2 of 8 hands, so you win about 3 times in 4.
- **Example:** the stack shuffles to [you, 유나, 민수, you, 철수,
  유나, 민수, 철수] and the target is floor 11. Counting: floor 11
  lands on hand 3 (민수) — 민수 loses, you collect 2× your bet.

### 훈민정음 (Korean drinking game)

- **Goal:** outlast the AI in a Korean initial-sound word game.
  Given two initials (e.g. ㄱㅅ), players alternate naming
  two-syllable words starting with those sounds (가수, 감사, …).
  Repeating a word or running out of words loses.
- **How a round works:** `StartHunmin(bet)` picks an initial pair
  and a rival. `SubmitWord(word)` checks your word against the
  on-chain dictionary (5 pairs, 323 words) — invalid or repeated
  words are rejected and you may retry. The AI then answers with an
  unused dictionary word, fumbling by its personality mistake rate.
  You must answer within **120 blocks** of the last exchange.
- **Win/lose:** the AI cannot answer (dictionary exhausted or a
  fumble) → you win **2× bet + score**. Answering after the
  deadline loses the bet and adds 취기 +1.
- **Example:** initials ㅅㄱ. You say 사과 (apple); the AI answers
  사고; you say 시간… until one side repeats a word or goes blank.

### 딸기게임 (Strawberry, Korean drinking game)

- **Goal:** tap the strawberry exactly as many times as the round
  demands. In the original game players chant "딸기" the shown
  number of times; one tap too many or too few loses.
- **How a round works:** `StartBerry(bet)` opens round 1 with a
  target count (1–5). `SubmitBerry(taps)` in blocks H+1..H+8 must
  equal the target exactly. The AI must also survive each round
  (personality mistake roll).
- **Win/lose:** a wrong count or an expired round loses the bet
  (취기 +1). An AI fumble — or surviving all **10 rounds** — wins
  **3× bet + 15 points**.
- **Example:** target 4. You tap 4 → round 2, target 2. You tap 2…
  in round 6 the AI taps 3 for a target of 2 and fumbles: you win.

### 취기 (drunkenness)

Losing any party game (BR31, Up-Down, 369, 아파트, 훈민정음,
딸기게임) adds 취기 +1; winning removes 1. At 취기 5 your tavern
must rest — party games lock for 600 blocks, then 취기 resets to 2.
AI rivals have personalities: 고수 (2% mistakes, optimal), 허당
(25%), 승부욕 (10%, rematch bonus), 얄미운 (8%, bluffs), 초보
(35%). Their moves derive from block data and these parameters, so
every AI decision is recomputable.

## Why on-chain

- **Every state transition is a transaction.** Brewing, serving, purchases, and reward claims update realm state through transactions. Read-only views do not change state.
- **Serving targets come from block data.** The realm derives bounce targets and validates serves itself rather than accepting a client-reported score. Players cannot simply submit a fabricated score.
- **No game server.** Game rules and persistent state live in the realm. A client displays that state and submits transactions; it is not an authority over outcomes.

Block-derived targets make scoring independently verifiable, but are not a source of secret randomness or proof that a human timed a click. Resistance to bots and transaction-ordering advantages requires separate consideration.

## Security & v2 roadmap

The realm was reviewed against Gno.land's official AI contract-review checklist before submission. Fund safety is clean: v1 moves no GNOT, in-game coins are non-transferable accounting units minted through a single capped path, and every mutating function enforces tavern ownership. The review also identified game-integrity hardening to complete in v2, before any real-money surface (prizes or the on-chain premium shop) is attached. **That hardening is implemented in `realm-v2/` (73/73 tests pass; see [CHANGELOG.md](CHANGELOG.md))** and deploys at `tavern/v2` after v1 activation and smoke test:

- **Caller-context hardening (done):** identity checks use the `cur.IsCurrent()` / `cur.Previous().IsUser()` pattern; realm-to-realm calls are rejected, so calls routed through other realms cannot act on a player's tavern outside the player's own transaction intent. `chain/runtime/unsafe` is no longer imported.
- **Outcome determination (done):** every game outcome derives from a commit-reveal seed — the player's secret, committed at open, mixed with an entropy checkpoint recorded after the game opened (16-block epochs, snapshotted from a global accumulator every mutating call feeds). Results cannot be precomputed when a round opens or ground by choosing a resolve block; abandoning a game past the 96-block reveal window forfeits the bet.
- **Duel scoring (done):** taps are committed blind (`CommitDuelTaps`) and revealed against a seed-derived rival score; the tap cap is relative to the rival's pace, removing the guaranteed-win path. Tap counts remain client-reported within a plausible cap — the chain verifies plausibility and outcome secrecy, not physical tapping.
- **Render hygiene (done):** reflected path keys in rendered markdown are escaped, and non-address keys render as `(invalid address)`.
- **Slot-machine removal (done):** the slot logic is deleted from the v2 realm. The demo already dropped the slot machine because it duplicated the attendance gacha; v2 removes the on-chain counterpart so no chance-based coin game remains next to the prize economy.
- **Attendance gacha (done):** commit-reveal draws on-chain; tickets only from attendance streaks, prizes are in-game coins with published probabilities, no GNOT purchase or staking.
- **Prize-economy settlement (still planned):** implement the 30/70 fee split and skill-based prize-pool payout only on top of the hardened outcome determination above — payouts never attach to precomputable results. On-chain `BuyItem`, `MixCocktail`, and `PlaySurvival` ship in that later release; the payment entry point must additionally require `cur.Previous().IsUserCall()`.

The v1 honesty model — what the chain guarantees and what it does not — is documented in the realm header and preserved in v2, together with v2's residual risks (bounded validator ordering influence within a checkpoint epoch; client secret custody; client-reported taps).

## Deployment record (Onyx testnet)

| Item | Value |
| --- | --- |
| Package | `gno.land/r/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/tavern` |
| Chain | Onyx (`onyx-1`), RPC `https://rpc.onyx.testnets.gno.land:443` |
| Broadcast | 2026-12-05 09:51 KST, height 1631389 |
| TX | `DJRl1nNaK7totdNacvtQuBkQO4wgMp1bbGp492vI9Xg=` |
| Cost | ≈79.5 GNOT (1 GNOT gas fee + ≈78.5 GNOT storage for 784,811 bytes), faucet-funded |
| Status | Package submitted; Onyx holds new packages inert until a package approver enables them ("Not Yet Enabled" on gnoweb). Smoke tests (Register → BuyIngredients → StartBrew) run immediately on activation; the browser demo covers play in the meantime. |

## Tech

- **Gno realm:** game rules, player actions, and persistent tavern state.
- **AVL storage:** indexed storage for players, taverns, quests, and leaderboard entries.
- **Block-height time:** brewing durations, customer deadlines, and serving windows use chain progress rather than a server clock. Wall-clock duration depends on block production.

## How to run locally

Install the Gno toolchain (`gno`, `gnodev`, `gnokey`) from
[gnolang/gno](https://github.com/gnolang/gno) (`make build`), then from
the repository root:

```sh
# 1. Substitute your address into the module path (see Repository layout).
sed -i 's/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/g1YOURADDRESS/' realm/gnomod.toml

# 2. Run the test suite (72 tests; vendored deps under p/nt/ make this offline).
gno test ./realm

# 3. Start a local development chain with a funded dev key.
gnokey add player1
gnodev local -add-account player1 -empty-blocks

# 4. In another terminal, deploy the realm to the local chain.
gnokey maketx addpkg \
  -pkgpath gno.land/r/g1YOURADDRESS/tavern \
  -pkgdir ./realm \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -broadcast -chainid dev -remote 127.0.0.1:26657 \
  player1

# 5. Play: register your tavern, then open http://127.0.0.1:8888/r/g1YOURADDRESS/tavern
gnokey maketx call \
  -pkgpath gno.land/r/g1YOURADDRESS/tavern \
  -func Register \
  -gas-fee 1000000ugnot -gas-wanted 30000000 \
  -broadcast -chainid dev -remote 127.0.0.1:26657 \
  player1
```

Local state is for development only; it is separate from Onyx testnet
state. The realm was verified end-to-end this way: full management
loop, identity-stable customers across renders, combo-snapshot payout
consistency, and party-game AI replication — every coin delta matched
the design formulas.

## How to deploy

Full walkthrough (key creation, faucet, simulate, broadcast,
verification, submission checklist): **[DEPLOY.md](DEPLOY.md)**.

Short version — you need a `gnokey` key you control, Onyx testnet
GNOT from [faucet.gno.land](https://faucet.gno.land), and the
address substitution from Repository layout:

```sh
# Simulate first (no broadcast):
gnokey maketx addpkg \
  -pkgpath gno.land/r/g1YOURADDRESS/tavern \
  -pkgdir ./realm \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -simulate only \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  YOURKEY

# Broadcast (swap -simulate only for -broadcast):
gnokey maketx addpkg \
  -pkgpath gno.land/r/g1YOURADDRESS/tavern \
  -pkgdir ./realm \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -broadcast \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  YOURKEY
```

Then open `https://onyx.testnets.gno.land/r/g1YOURADDRESS/tavern` and
register your tavern. Deployment fees are paid in testnet `ugnot`,
not in-game coins. Total deploy cost is ≈79.5 GNOT (1 GNOT gas fee +
≈78.5 GNOT storage deposit for 784,811 bytes) — one 300-GNOT faucet
claim covers it with room to play.

**Gas guidance (measured on a local chain with the final realm):**
`addpkg` from `realm/` used **437,251,910 gas** — `addpkg` compiles
`tavern_test.gno` along with the realm (storage is identical either
way; without the test file the same deploy measures 335.5M). Set
**gas-wanted 500M** (400M runs out of gas from the repo layout).
Serve calls are the heaviest routine transactions (`OpenServe` ≈9–17M,
`ResolveServe` ≈9–11M; long-idle syncs push toward the high end):
use **gas-wanted 30M** for serve calls. Party-game calls measured up
to ≈17.4M (`SubmitWord`, `StartBerry`): **gas-wanted ~20M** covers
them, and 30M covers every call measured. Run `-simulate only` first
to confirm the exact figures on Onyx's fee schedule. Note Onyx
produces a block roughly every 5 seconds, so block-denominated
timers (brew 30 blocks ≈ 2.5 min, serve window 8 blocks ≈ 40 s) run
about 5× slower in wall-clock than on a 1 s local chain.

## Sustainability: why this game keeps players

The hackathon build is a complete loop — brew, bounce-serve, earn, upgrade, compete — with daily quests, season scoring, and a leaderboard. That loop alone retains players for days, not months. The roadmap below is how the game becomes durable, in three layers:

1. **An economy that outlives the session.** Tavern coins become a GRC20 token with on-chain issuance and sinks (ingredient markets, upgrade costs, seasonal entry fees). Earnings stop being a number in one realm and become an asset players can trade, spend, and carry between seasons.
2. **Players interacting with players.** Tavern visits (inspect and tip other keepers), ingredient trading between taverns, and cooperative festival events where the whole street of taverns fills a shared order board. A leaderboard ranks you; a street gives you neighbors.
3. **Content that rotates.** Seasonal recipes, festival quests, and seasonal leaderboards with fresh scoring weights. Each season resets the race without erasing what a keeper built, so veterans keep their tavern and newcomers still have a shot.

### Roadmap

- **Phase 1 (hackathon build, deployed on Onyx — package activation pending):** full management loop — brewing, two-phase bounce serving with combos, customers with preferences and patience, upgrades, daily quests, season scoring, leaderboard, side games, six Korean party games against AI rivals, and chain-store expansion (up to 30 stores with passive income and customer tiers). Verified end-to-end on a local chain; 72/72 unit tests pass.
- **Phase 2 (months 1–3):** GRC20 tavern coin, ingredient marketplace between players, tavern visits with tipping, first seasonal festival (limited recipe + shared order board).
- **Phase 3 (months 4–6):** guild streets (group taverns with shared bonuses), seasonal leaderboards with carry-over rewards, spectator-friendly serve replays, mainnet readiness review.

Each phase ships as a realm upgrade players can verify on-chain; no phase depends on a private server or off-chain state. Progress is measurable in public: active taverns, serves per day, and season participation are all readable from realm state.

## Contact / Support

Bug reports and inquiries: **81kkll9@gmail.com**

## License

MIT. See [LICENSE](LICENSE) for the full license text.
