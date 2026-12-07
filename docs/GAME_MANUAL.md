# Pocha Tycoon: God of Drinking Games — Player Manual

Welcome to **Pocha Tycoon**, the on-chain pojangmacha (Korean street tavern) management game on Gno.land. Brew drinks, serve customers, win drinking games, invent cocktails, and grow a single street stall into a 30-store franchise.

Everything in this game is virtual and comic — losing a game only raises your in-game drunkenness meter. No real drinking, ever. All characters are fictional adults, and nothing in the game rewards or encourages real-world drinking. All character and item art was AI-generated for this project.

> **Where to play:** the browser demo at https://muse.ai/s/sulgeimyi-sin-k-drinking-game-xuk6xnmlxlfxyt8/pGGfhe81Rau9G72NqaE3ImSWzyyNwLoRsQLjoLE81jk presents the full game (story campaign, cocktail lab, premium shop, 3D view). The Gno.land realm on Onyx testnet (`gno.land/r/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/tavern`) enforces the core loop — economy, brewing, BOUNCE serving, chain stores, duels, dice and high-low, and six Korean party games — and the demo's Adena wallet connection switches to real realm transactions once the package is enabled. Sections marked *(demo)* describe systems that live in the browser client today and move on-chain in realm v2.

---

## Table of Contents

1. [Getting Started](#1-getting-started)
2. [Character Select](#2-character-select)
3. [The Daily Loop](#3-the-daily-loop)
4. [Brewing & Serving](#4-brewing--serving)
5. [Customers, Personalities & Drunkenness](#5-customers-personalities--drunkenness)
6. [Drinking Games](#6-drinking-games)
7. [Survival Mode](#7-survival-mode)
8. [Cocktail Lab & Menu Development](#8-cocktail-lab--menu-development)
9. [Premium GNOT Shop](#9-premium-gnot-shop)
10. [Rankings](#10-rankings)
11. [Chain Stores](#11-chain-stores)
12. [Random Events & Regulars](#12-random-events--regulars)
13. [Tables, Big Eaters, Attendance & Gacha *(demo)*](#13-tables-big-eaters-attendance--gacha-demo)
14. [Tips & Strategy](#14-tips--strategy)
15. [FAQ](#15-faq)
16. [Story: The Missing Champion's Ledger *(demo)*](#16-story-the-missing-champions-ledger-demo)
17. [한국어 요약](#17-한국어-요약)

---

## 1. Getting Started

1. Open the game and press **Register**. Your tavern starts with **180 coins**.
2. Choose your character (see below) and give them a name.
3. Buy ingredients from the shop, then brew your first batch — **ale** is ready fastest.
4. When customers arrive, serve them with the **BOUNCE** timing game.
5. Between orders, accept game challenges, mix new menus, and spend your earnings on outfits, interiors, and new stores.

**Languages:** The game supports 8 languages — English (default), 한국어, 日本語, 中文, Русский, Türkçe, Tiếng Việt, Bahasa Indonesia. Switch anytime from the language selector. Each language has its own word game (see §6).

**Coins vs. GNOT:** Coins are the in-game currency you earn and spend on ingredients, brewing, and stores. GNOT is the Gno.land chain token used only in the premium shop (§9). On testnet, GNOT comes free from the faucet; on mainnet it is real GNOT.

---

## 2. Character Select

At the start you choose who runs your tavern:

- **Gender tabs:** switch between **All / Female / Male** to browse characters. Female characters include Arin (the main heroine), Yuna, and the bartender; male characters include the default owner, Minsu, Cheolsu, and the chef.
- **Name your character:** type any name (up to 16 characters). Leave it blank to keep the character's original name. Your chosen name appears everywhere — duels, the tavern floor, the shop.
- **Change later:** open your current character in the **Character Shop** to rename anytime.
- **Outfits & hats:** buy outfits (hanbok, party dress, casual hoodie) and hats (pocha look, soju green cap, squid pink hood, golden crown, the legendary red gat) with coins. Equipping an outfit changes your portrait in scenes.

Arin is selected by default. There is no wrong choice — characters differ in look and flavor, not in stats.

---

## 3. The Daily Loop

One business day flows like this:

1. **Prepare:** check ingredient stock and start brews. Slow drinks (berry wine) should be started early.
2. **Serve:** customers arrive over time. Serve each before their patience runs out. Perfect serves build combos; combos multiply payouts.
3. **Play:** customers and rivals challenge you to drinking games. Winning earns coins and fame; losing raises your drunkenness.
4. **Develop:** visit the cocktail lab to test new combinations. A successful new menu launches with a 3-day sales surge.
5. **Settle:** at day's end, revenue, costs, rank changes, and quest progress are tallied. Chain stores pay out passive income.
6. **Repeat:** daily quests refresh, regulars return, and rival taverns grow — your rank can slip if you idle.

**Golden Hour:** a timed rush where orders and payouts spike. Keep brews ready before it hits.

---

## 4. Brewing & Serving

### Brewing

| Drink | Brew time | Yield | Notes |
|---|---|---|---|
| Ale | 30 blocks | 3 mugs | Fast, cheap, everyday seller |
| Mead | 90 blocks | 3 mugs | Mid-tier, better margin |
| Berry wine | 180 blocks | 3 mugs | Slow, premium price |

Brew time is measured in **blocks**, so it advances with the chain, not your wall clock. Plan ahead: a berry wine started now is ready three times later than an ale.

### Serving (BOUNCE)

Serving is a two-phase timing game:

1. A target marker bounces across positions, moving **3 positions per block**. Because the target derives from block data, it cannot be faked or replayed.
2. Tap to stop the marker in the target zone. **Perfect** landings pay the most and build your combo; near misses pay less; wild misses may spill the drink.
3. Serve before the customer's **patience** bar empties. Expired customers leave unpaid and hurt your fame.

**Combo milestones:** consecutive good serves stack a combo multiplier. Protect the streak — one sloppy serve resets it.

---

## 5. Customers, Personalities & Drunkenness

Every customer has a **personality tag** shown on their card:

| Tag | Behavior |
|---|---|
| Pro (고수) | High game success rate — hard to beat |
| Braggart (허세왕) | Confident but mistake-prone |
| Competitive (승부욕) | Demands a rematch when beaten |
| Genius (천재) | Strong at number games (31, Up-Down, 369) |
| Oblivious (눈치없음) | Weak at 눈치게임-style timing reads |
| Drunkard (취객) | Mistakes rise sharply as drunkenness climbs |
| Bluffer (사기꾼) | Strong in bluffing/psychology moments |
| Rich guest (부자) | Bigger tips and game rewards |

**Drunkenness gauge:** each customer's 취기 rises as they drink (shown as a percentage in the demo). Higher drunkenness changes their expressions and lines — and their error rate. A drunk Pro is beatable; a drunk Drunkard is a coin fountain. Your own drunkenness rises by 1 step each time you lose a party game (winning removes 1). At 5 steps your tavern must rest: party games lock for a while, then your drunkenness settles back to 2. Know when to stop challenging.

**Customer tiers:** from students to chaebol heirs, higher tiers pay price multipliers up to ×4.0. Premium menus attract them.

---

## 6. Drinking Games

All games are played against AI rivals whose moves derive from block data — results are verifiable on-chain. Losing any game raises your drunkenness instead of costing real drinks.

### Chug Duel
Head-to-head speed duel against **4 rival owners**, each with a distinct AI personality (flawless pro, mistake-prone comic, rematch-hungry rival, and more). Tap faster than your rival within the block-capped window to win. Beating district bosses unlocks new districts for chain expansion.

### 31 Game (BR31, 베스킨라빈스31)
Players take turns counting up, saying 1–3 numbers per turn. Whoever is forced to say **31** loses. Strategy: control the count so your opponent lands on 31 — taking 30 wins the game.

### Up-Down
A secret number from 1 to 50 is fixed at the start. Guess, and you are told **Up** (secret is higher) or **Down** (lower). You have at most **8 guesses**: find it in 3 or fewer for a 5× payout, 5 or fewer for 3×, 7 or fewer for 2×, and exactly 8 returns your stake. Run out of guesses and you lose the bet.

### 369
Count upward in turns. Any number containing **3, 6, or 9** must be replaced with a clap (one clap per such digit: 33 = two claps). Say the number instead of clapping — or clap wrong — and you lose. The AI rival may also fumble; survive to 99 and you win outright.

### 아파트 (Apartment)
Everyone stacks two hands in the center (you plus 3 AI rivals = 8 hands). The stack order is shuffled and a target floor (5–28) is set; floors count up the stack cyclically, and whose hand is counted on the target floor loses. You hold 2 of 8 hands, so you win about 3 times in 4 — a pure tension game: watch the count, not the hands.

### 훈민정음 (Hunminjeongeum)
A Korean initial-consonant word game. You are given initial consonants (초성) and must answer with a real Korean word matching them, drawn from a **323-word on-chain dictionary**. Fail to answer in time and you lose.

**Per-language word games:** each language replaces 훈민정음 with a native equivalent — English **Initials**, Japanese **shiritori**, Chinese **idiom-chain （成语接龙）**, Russian **Goroda** (cities), Turkish **Kelime Oyunu**, Vietnamese **Nối Từ**, Indonesian **Sambung Kata**.

### 딸기게임 (Strawberry Game)
Each round shows a target count (1–5). Tap the strawberry **exactly** that many times — one tap too many or too few loses. The AI rival must survive each round too, and may fumble. Survive all **10 rounds** (or watch the AI fumble first) to win 3× your bet.

### Bottle-Cap Flick (소주 병뚜껑)
Flick the twisted tail of a soju bottle cap. A power gauge sweeps back and forth — stop it in the sweet zone to snap the tail off cleanly. Too weak and nothing happens; too strong and you overshoot. Snap it to win.

### Titanic (타이타닉)
A shot glass floats in a beer glass. Players alternate pouring a little soju into the floating glass, choosing how much to risk each turn. Whoever makes the shot glass **sink** loses. Small pours are safe; big pours end the game — on someone.

### Pirate Roulette (해적 룰렛)
Take turns inserting swords into slots in a barrel. One slot pops the pirate out — whoever triggers it loses. Simple, tense, and entirely about nerve.

### Casino Corner (published odds)
- **Dice:** EV 90.4% (house edge 9.6%) — roll 2 dice against the house gnome's 2 dice + 1 house die; doubles pay 4×, ties refund.
- **High-Low:** EV 91.3% (house edge 8.7%) — guess higher or lower than the shown card; correct guesses climb a payout ladder, one wrong guess loses the pot.

Odds are published in-game and enforced on-chain. Treat the casino as entertainment, not income. (Realm v1 also contains a slot machine; it was removed from the browser demo because it duplicated the attendance gacha's role, and its logic is scheduled for removal in realm v2.)

---

## 7. Survival Mode

**술자리 서바이벌 — last one standing.**

- You plus **7 NPCs** enter. The bracket shows all 8 seats.
- Each round uses a different game: **눈치게임 → 369 → 아파트 → 31** (final).
- Rounds eliminate players (8 → 6 → 4 → 2 → 1). If you are eliminated, the mode ends.
- The sole survivor wins a coin prize and a title (e.g., 전설의 술게임 마스터, "Legendary Drinking-Game Master").

Survival reuses the games you already know — the pressure is new. Watch personalities: a Genius in the final 31 round is dangerous; a Drunkard late in the night is not.

---

## 8. Cocktail Lab & Menu Development

The lab is where taverns are made.

### Mixing
1. Pick **2–3 ingredients**: base drinks (soju, beer, makgeolli, whisky), mixers (fruit, soda, syrup), and rare items from the premium shop.
2. Mix. A good combination becomes a **new menu item** with its own price and popularity. A bad combination fails and consumes the ingredients.
3. Known starters: **소맥** (soju + beer), **highball** (whisky + soda), **fruit soju**, **fruit makgeolli**. From there, experiment.

### Recipe Book & Hidden Recipes
Every discovered recipe is recorded in your **recipe book**. Some **special menus** use rare ingredients (gold leaf, wild ginseng, truffle, imported fruit, caviar, saffron) — and a few **hidden recipes** have no hints at all. Only experimentation finds them. Special menus carry very high prices.

### New-Menu Launches
Developing a menu triggers a **launch announcement**: a banner with the menu's name and price, a **NEW** badge on the menu board, a recipe-book entry, and a **3-day launch effect** — higher orders for that menu and more customers overall. Rarer combinations launch bigger and raise fame faster. Occasionally a guest arrives who orders **only** special menus — keep one ready.

### Why Premium Menus Matter
Expensive menus do more than sell: their buyers tip more, raise your fame, convert into regulars more often, and increase VIP visit frequency. A tavern known for one legendary cocktail out-earns a tavern with ten cheap ones.

---

## 9. Premium GNOT Shop

The premium shop sells items for **GNOT**, the Gno.land token. On testnet, claim free GNOT from the faucet; on mainnet, purchases use real GNOT through the on-chain `BuyItem` function, and in-game GNOT fees split **30% to the developer and 70% to the season prize pool** (see §13).

> **Status:** in the browser demo, purchases are simulated against a testnet GNOT balance (starting balance 100, faucet +50) and every item's effect applies immediately. On-chain settlement via `BuyItem` ships with realm v2, together with the security hardening described in the README.

### Categories
- **Rare ingredients:** gold leaf, wild ginseng, truffle, imported fruit, caviar, saffron — fuel for special and hidden recipes.
- **Premium drinks:** aged whisky, limited-edition soju, vintage wine, craft makgeolli — high-price menu bases that draw VIPs.
- **Outfits:** premium character outfits with cosmetic flair and small bonuses.
- **Interiors:** neon, hanok, retro, rooftop, izakaya themes — buying one **actually changes your tavern's background theme**.
- **Impact items:** VIP invitation (guaranteed VIP visit), fame boost, Golden Hour extender, regular summon ticket, revenue doubler coupon, ingredient box.

### How Buying Works
1. Select an item and review its GNOT price.
2. Confirm the purchase. Your GNOT balance is deducted; insufficient balance shows a notice instead.
3. The item applies immediately: ingredients enter lab inventory, interiors switch your theme, boosts multiply settlement, outfits become equippable. Owned items are listed in your **inventory**.

### Fairness
Premium items buy convenience, cosmetics, and menu potential — **not ranking dominance**. Rankings reward store growth, customers, revenue, and fame earned through play; casino odds are identical for everyone and published. See the roadmap pledge for the full fairness commitments.

---

## 10. Rankings

The **Ranking** tab compares your tavern against **12 rival taverns** in four categories:

| Category | Measures |
|---|---|
| Store count | Chain stores owned |
| Cumulative customers | Total guests served |
| Revenue | Sales and profit rate (%) |
| Fame | Reputation score |

- Your tavern is highlighted in gold; **▲▼** markers show daily movement. Rival numbers drift at each day's settlement, so standing still means falling behind.
- **Milestone rewards:** first entry into **TOP 10**, **TOP 3**, and **#1** in a category pays coins and fame (once per category).
- **Titles:** your best rank grants a title — Rising Owner → Neighborhood Star Owner → **Neighborhood Pocha Emperor**.
- The settlement modal shows your current best rank each day.
- On-chain, rankings connect to the realm's **season leaderboard** (`GetSeasonLeaderboard`) — after mainnet launch, this becomes real player-vs-player competition.

---

## 11. Chain Stores

Grow from one stall to a franchise of **30 stores**:

- Open new stores with coins; costs rise with each store (200 × n^1.6 in the realm's economy).
- Stores earn **passive income** automatically, claimed at settlement. Accrual caps at **7 days** — claim regularly or leave money on the table.
- **District bosses** gate expansion: beat a rival owner in a Chug Duel to unlock the next district.
- Venue upgrades visibly transform your shop — from street stall (포장마차) to rooftop bar (루프탑 바) to franchise HQ (프랜차이즈 본사) — and stage backgrounds grow more splendid as you advance.

Chain income is the long game: a few stores cover ingredient costs; a full franchise funds premium experimentation.

---

## 12. Random Events & Regulars

### Random Events
During business, events strike at random:
- **Rainy day:** more customers; pajeon and makgeolli orders double.
- **Blackout:** the lights die. Clear a timed memory game to restore power — fail, and the day ends early.
- **VIP visit:** a special guest multiplies tips and XP for a limited time.

### Regulars (단골)
Serving premium drinks gives each guest a chance to become a **regular** (max 12). Regulars:
- Return **every day** and order premium menus
- Pay **1.5×** on serving revenue and game bonuses
- Carry a 💖 regular tag so you can spot them

Your regular count shows on the business panel. Premium menus are the fastest way to grow it — which is why the cocktail lab matters.

### Daily Quests
Quests refresh daily (serve X customers, win Y games, launch a menu…). Completing them pays coins and fame and feeds your season score.

---

## 13. Tables, Big Eaters, Attendance & Gacha *(demo)*

### Tables & turnover
Your tavern starts with **2 tables** (4 seats each). Buy more tables with coins — up to **6** — and upgrade any table to **6 seats**; higher table counts unlock as your level and store count grow. Each table runs its own customer cycle (order → serve → eat → leave) with a visible patience bar: serve quickly and the table turns over for the next party; let patience run out and the party leaves, costing reputation. Your **turnover rate** (parties served per day) feeds daily settlement bonuses and reputation, so a well-run floor out-earns a bigger, slower one. The premium shop's turnover-boost item speeds the cycle further.

### Big-eater customers
Occasionally a **big eater** walks in — a rare guest who orders **3–5 rounds in a row**, stacks plates visibly, and pays roughly **3× the usual ticket**. Big eaters appear more often as your fame and store count grow. Sometimes one triggers an **eating contest**: serve every order within 90 seconds for bonus coins and fame. A big eater slows that table's turnover but raises its average bill, so deciding whom to serve first becomes a real choice. Big eaters are recorded in the customer codex as a rare entry, and serving one alongside the mukbang-YouTuber regular grants a synergy bonus.

### Attendance & gacha
The **gacha** is a fun element, deliberately separated from money:

- **Tickets come only from attendance.** Attendance counts days with **on-chain activity** — serving, brewing, duels, and other realm transactions — not mere logins. A **7-day streak grants 1 ticket**; a **30-day streak grants 5 tickets**. The attendance calendar shows each day's chain activity, and tickets can **never be bought with GNOT or cash**. No GNOT is staked in the gacha.
- **Prizes are growth items only:** EXP boosts, stat-up tickets, brewing/serving speed boosts, staff level-up materials, and a legendary outfit package — across **5 tiers with published probabilities** shown on the gacha screen. In-game items have **no cash value**, and there are no paid random draws anywhere in the game.
- The gacha has its own tab and a home-screen banner showing your ticket count and days until the next attendance reward. Realm v2 will run draws with a commit-reveal scheme so every result is verifiable after the fact.

### Season prize pool
In-game GNOT fees split **30% to the developer / 70% to the season prize pool**. At season end the pool pays out by final season ranking, modeled on the Gnome Tavern hackathon itself: **1st place 20%, 2nd place 10%, ranks 3–16 share the remainder equally**, plus a **retention bonus** for players who stay active across consecutive seasons. Payouts are skill-based (ranking) only, and team-funded wallet activity is excluded from every usage count. Settlement runs on-chain in realm v2, after the security hardening described in the README.

---

## 14. Tips & Strategy

1. **Brew ahead.** Berry wine takes 180 blocks. Start slow brews before you need them; keep ale flowing for walk-ins.
2. **Protect the combo.** A Perfect streak out-earns scattered good serves. Slow down on the tap when the streak is long.
3. **Read personalities.** Challenge Braggart and Drunkard guests; respect Pros early in the night and duel them late, when drunkenness has softened them.
4. **Launch menus in waves.** A launch surge lasts 3 days. Stagger discoveries so a NEW badge is almost always on your board.
5. **Feed the regulars.** Premium servings convert guests. Twelve regulars paying 1.5× daily is a second income stream.
6. **Claim chain income.** Passive accrual caps at 7 days. Settle daily.
7. **Experiment cheap, then rare.** Learn the lab with basic ingredients before burning gold leaf on guesses. Hidden recipes reward systematic trials — change one ingredient at a time.
8. **Watch the rankings daily.** Rivals grow while you sleep. A category you ignore is a category you lose.
9. **Casino discipline.** Published EVs are below 100% — the house wins over time. Play for fun and season score, never as a recovery plan.
10. **Know your drunkenness.** Your own gauge degrades your serving. After two losses, serve a few rounds before challenging again.

---

## 15. FAQ

**Is any real drinking involved?**
No. All penalties are virtual — a drunkenness meter, comic lines, and coin losses. The game never asks you to drink anything.

**What do I need to play?**
A browser for the demo. On-chain play uses a Gno.land wallet (e.g., Adena) on the Onyx testnet during the hackathon, and mainnet (`gnoland-1`) after launch.

**How do I get GNOT for the premium shop?**
On testnet, from the free faucet (faucet.gno.land). On mainnet, GNOT is a listed token (e.g., KuCoin) — purchases then use real GNOT.

**Are the casino games fair?**
Odds are published (dice 90.4% EV, high-low 91.3%) and enforced by the realm. Outcomes derive from block data and are verifiable on-chain. (Realm v1 also contains a slot machine, removed from the demo because it duplicated the attendance gacha; its logic is scheduled for removal in realm v2.)

**Can paying players dominate the rankings?**
Premium items buy ingredients, cosmetics, interiors, and convenience boosts. Rankings measure stores, customers, revenue, and fame built through play, and the same odds apply to everyone. The roadmap pledge commits to no pay-to-win ranking mechanics.

**Why did my new cocktail fail?**
Not every combination works. Failed mixes consume the ingredients. Try changing one ingredient at a time, and check your recipe book for what you have already proven.

**My rank dropped overnight. Why?**
Rival taverns grow at every settlement. If your numbers stood still, theirs passed you. Serve, launch, and expand daily to hold position.

**Can I change my character's name or look later?**
Yes — rename in the character shop, and buy outfits and hats with coins (or premium outfits with GNOT) anytime.

**What happens after the hackathon?**
Mainnet launch on `gnoland-1`, monthly content updates, and a Gno.land Grants application. See `ROADMAP_PLEDGE.md`.

---

## 16. Story: The Missing Champion's Ledger *(demo)*

On the night you open your first pocha, a quiet regular named **Deok-su** leaves behind an old ledger. It records a legendary drinking-game championship — but the winner's name has been erased. All that remains are the stamps of the taverns that once hosted the tournament.

Your long-term quest is to rebuild that championship. The rule is simple: **opening a store creates a venue; beating a rival recruits a person.** Every system you already play feeds the story.

### Seasons and chapters

- **Season 1 · First Invitation (stores 1–3):** Deok-su hands you the ledger. Your first settlement plays out differently depending on profit or loss — either way, the story continues. Beat **Minsu** in the first map stage to earn the ledger's first stamp. When you open store #3, Minsu returns — no longer an opponent, but the first entrant of your regional tournament.
- **Season 2 · The Queen of Hongdae (stores 5–10):** the strawberry-game rival match becomes the Hongdae qualifier. The Queen offers to promote the tournament — in exchange for exclusive hosting rights to the final. Your choice in that event changes who shows up, and what they say, when store #10 opens.
- **Seasons 3–5 · The Championship (stores 20–30):** the final map match earns your player's license; the match against the liquor-chaebol chairman is for the right to host the final. Opening store #30 is the headquarters epilogue. Following Deok-su's and Baekho's bond episodes to the end reveals what really happened to the first champion.

Chapters (12 in total) unlock in order. Each has an opening scene that tells you **what to do next and why**, and a result scene that plays right after the settlement or store opening that completes it. Progress you earned before a chapter opened still counts — the scenes simply play in sequence.

### Systems that carry the story

- **Drinking-game RPG:** every game trains a stat — 369 builds Focus, BR31 builds Strategy, Strawberry builds Reflex, Apartment builds Luck, Hunminjeongeum builds Language, Nunchi builds Judgment, Image Game builds Sociability, Sonbyeongho builds Mind Games, Bottle-Cap builds Accuracy, and cocktail mixing builds Craft. Wins grant stat growth and bonus coins.
- **Districts:** eight neighborhoods (Sinchon, Konkuk, Hongdae, Jongno, Itaewon, Gangnam, Haeundae, Jeju) with occupancy rates and venue tiers from Lv.1 Alley Stall to Lv.6 Luxury Pocha. Each district has its own crowd, rent, prices, and favorite menu.
- **Choice events:** rain, heat waves, festivals, company dinners, ingredient price spikes, acquisition offers — 20 events whose choices leave lasting marks on your coins, fame, flags, and even the weather.
- **Regular bonds:** eight regulars (a job-seeker, an unknown singer, a retired chef, a corporate worker, a small YouTuber, a mysterious grandfather, a rival tavern's staffer, a drinking-game master) with affinity 1–10 and life episodes at 3, 6, and 10. Finishing a bond can unlock a legendary recipe, a special staff member, or a hidden investor. Deok-su himself appears as a customer after your first settlement — serve his order to open his first bond scene.
- **Codexes:** collect 10 customer types (common → rare → hero → legendary, from office workers to a Michelin inspector) and 9 food recipes, including hidden combinations like cheese tteokbokki. Completed entries grant serving bonuses.
- **Staff:** hire and level up five staff — a part-timer who serves automatically, a veteran chef (+30% brewing speed), a friendly manager, a popular influencer, and the legendary Pocha Auntie (+100% chain income).
- **National Pocha Tournament:** a 7-day-cycle tournament with opponent targets announced before you enter, so preparing — serving more, launching menus, training stats — has a clear purpose.
- **Generational succession:** retire and hand the ledger to the next generation. Stores and operating records reset, but codexes, recipes, bonds, stats, and honors carry over into a new season.
- **Goal ladder:** from your first minute to day 180, the next milestone is always on screen — on the home strip and in the Story tab.

### 한국어 요약 (스토리)

첫 영업 밤, 단골 **덕수**가 우승자 이름이 지워진 오래된 대회 장부를 두고 갑니다. 남은 것은 대회를 열었던 포차들의 도장뿐. **지점을 열면 대회 장소가 생기고, 라이벌을 이기면 함께 대회를 열 사람이 생깁니다.** 지도 1스테이지 민수전에서 첫 도장을 얻고, 3호점 개업 때 민수가 첫 지역 대회 참가자로 돌아옵니다. 5~10호점에서는 홍대의 여왕과 예선을 치르고, 20~30호점에서는 선수 자격과 결승 개최권을 건 챔피언십이 열립니다. 덕수와 백호의 인연 에피소드를 끝까지 따라가면 초대 챔피언의 사연이 드러납니다. 술게임별 능력치 성장, 상권 점유율, 선택형 이벤트, 손님·음식 도감, 직원 고용, 전국 포차 대회, 세대교체까지 — 모든 장기 시스템이 이 하나의 이야기로 연결됩니다.

---

## 17. 한국어 요약

**포차 타이쿤: 술게임의 신**은 Gno.land 온체인 포장마차 경영 게임입니다.

- **시작:** 가게 등록(180코인) → 캐릭터 선택(남/여, 이름 변경 가능, 기본 주인공 아린) → 재료 구매·양조(에일 30블록/미드 90/베리와인 180, 각 3잔) → BOUNCE 타이밍 서빙
- **술게임:** 원샷 대결(라이벌 4명), 베스킨라빈스 31, 업다운, 369, 아파트, 훈민정음(323단어 사전), 딸기게임, 병뚜껑, 타이타닉, 해적 룰렛, 주사위·하이로우(확률 공개, 슬롯은 데모에서 제거·v2 삭제 예정), 서바이벌 모드(8인 탈락전)
- **칵테일 랩:** 재료 2~3개 조합으로 신메뉴 개발, 숨은 레시피·희귀 재료(금박·산삼·트러플), 신제품 출시 시 3일간 주문 폭주, 고가 메뉴는 팁·명성·단골 전환 혜택
- **프리미엄 샵:** GNOT으로 희귀 식재료·프리미엄 술·의상·인테리어·임팩트 아이템 구매, 구매 시 실제 효과 적용, 수수료는 개발자 30% / 시즌 상금풀 70%로 분배
- **성장:** 체인점 1→30(자동 수익, 7일 상한), 랭킹 4종(가게 수·손님 수·매출·명성), 단골 시스템(최대 12명, 수익 1.5배), 랜덤 이벤트(비·정전·VIP), 일일 퀘스트, 시즌 리더보드
- **테이블·가챠:** 테이블 2→6개 확장·회전 시스템, 대식가 손님과 먹방 대결, 체인 사용 출석(7일 1장·30일 5장)으로만 얻는 성장 아이템 가챠(확률 공개, 현금 가치 없음), 시즌 상금풀(1등 20%·2등 10%·3~16등 균등 + retention 보너스)
- **언어:** 8개 언어(영어 기본), 언어별 단어 게임 포함
- **공정성:** 확률 공개, 블록 데이터 기반 검증 가능한 결과, 랭킹은 실력·경영으로 경쟁 (페이투윈 없음)

자세한 내용은 위 영어 본문을 참고하세요. 해커톤 이후 계획은 `ROADMAP_PLEDGE.md`에 있습니다.
