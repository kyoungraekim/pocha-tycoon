# Pocha Tycoon: God of Drinking Games
## On-chain game design document

> **Pitch:** Run a tiny tavern with an oversized personality. Buy ingredients, brew increasingly profitable drinks, keep impatient adventurers happy, and land a perfect mug slide to earn tips and build a serving streak.
>
> **Platform:** Gno.land  
> **Game logic:** Gno  
> **Session length:** 3 minutes for a satisfying first session; several short visits per day for longer-term progression  
> **Time source:** Block height, with the design assumption that **1 block ≈ 1 second**

---

## 1. Design pillars

1. **A tavern that feels alive.** Customers arrive while drinks ferment, and different customers prefer different drinks.
2. **Short, satisfying interactions.** Buying, collecting, upgrading, and serving should each require one clear action.
3. **Meaningful scheduling.** Ale is fast, mead is dependable, and berry wine rewards advance planning.
4. **Permanent, verifiable progress.** Inventory, coins, brewing, service results, upgrades, quests, and rankings are authoritative on-chain.
5. **Cozy competition.** Leaderboards reward successful hospitality, not deposits or transferable wealth.
6. **Honest security claims.** On-chain validation prevents invalid outcomes; public deterministic inputs do **not** make a timing game bot-proof.

---

## 2. Core loop

```text
Buy ingredients
      ↓
Start brewing batches
      ↓
Wait in blocks while customers arrive
      ↓
Collect finished drinks
      ↓
Choose a customer and matching drink
      ↓
Open a BOUNCE serving round
      ↓
Submit a timing value from 0–100
      ↓
Earn sale revenue, tips, reputation, and seasonal score
      ↓
Expand tables, brewing capacity, and reputation
      ↺
```

### Player goals

| Horizon | Goal |
|---|---|
| First 30 seconds | Serve a drink and see a BOUNCE result |
| First 3 minutes | Complete the tutorial, brew ale, finish a daily quest, buy an upgrade |
| First day | Unlock mead and operate multiple brewing slots |
| Days 2–3 | Unlock berry wine and specialize production |
| Days 4–7 | Optimize customer mix, complete event objectives, compete for seasonal rank |

There is no combat, ingredient spoilage, or permanent bankruptcy.

---

## 3. Time and synchronization

### Global constants

| Constant | Value |
|---|---:|
| Design block duration | Approximately 1 second |
| Game day | 86,400 blocks |
| Season | 604,800 blocks |
| Serving-round lifetime | 8 blocks |
| Minimum interval between opening serving rounds | 2 blocks |
| Maximum offline customer simulation | 120 blocks |

Actual wall-clock duration depends on network block production.

```text
dayID    = (height - genesisHeight) / 86,400
seasonID = (height - genesisHeight) / 604,800
```

All divisions are integer divisions.

### Lazy progression

No background transaction is required.

Before each player mutation, `SyncPlayer`:

1. Removes expired customers.
2. Expires an overdue serving round.
3. Simulates eligible customer arrivals in chronological order.
4. Advances the player’s synchronization cursor.

Brewing completion is represented by `finishHeight`; drinks enter inventory only when collected.

### Offline customer limit

After a long absence, the game simulates only arrival opportunities in the latest 120 blocks.

- Older arrivals are discarded.
- Completed brews remain collectible indefinitely.
- No unattended income accrues.
- Ingredients, drinks, and coins never decay.
- Customer departures have no permanent reputation penalty.

This makes returning pleasant without rewarding a week of unattended accumulation.

---

## 4. Starting tavern

Each address may create one tavern.

| Starting asset | Amount |
|---|---:|
| Coins | 180 |
| Ale | 6 mugs |
| Hops | 12 |
| Barley | 12 |
| Honey | 4 |
| Berries | 4 |
| Tables | Level 1 |
| Brewery | Level 1 |
| Reputation | Level 1 |
| Waiting customers | 2 |

The two initial customers prefer ale and expire 60 blocks after creation.

Players begin with a wooden counter, a copper kettle, and a sign reading:

> **“Absolutely No Trolls Before Breakfast.”**

### Currency

**Coins are nontransferable game accounting units**, not a redeemable token.

- No deposits.
- No withdrawals.
- No purchasing leaderboard score.
- No player-to-player transfers in the initial version.

This avoids implying that a faucet-based game economy is a financial asset.

---

## 5. Ingredients and brewing

### Ingredient shop

The shop has unlimited stock at fixed prices.

| Ingredient | Price per unit |
|---|---:|
| Hops | 2 coins |
| Barley | 2 coins |
| Honey | 4 coins |
| Berries | 3 coins |

Purchases are atomic: either the full purchase succeeds or nothing changes.

### Recipes

Each batch produces **3 mugs**.

| Drink | Unlock | Ingredients per batch | Batch cost | Base brew time | Sale price per mug | Batch base revenue | Base gross profit |
|---|---|---|---:|---:|---:|---:|---:|
| Ale | Brewery 1 | 2 hops + 2 barley | 8 | 30 blocks | 6 | 18 | 10 |
| Mead | Brewery 2 | 3 honey + 1 barley | 14 | 90 blocks | 12 | 36 | 22 |
| Berry wine | Brewery 3 | 4 berries + 2 honey | 20 | 180 blocks | 18 | 54 | 34 |

Gross profit excludes tips, customer bonuses, reputation bonuses, and rewards.

### Production rules

- Starting a batch consumes ingredients immediately.
- Each brewing slot holds one batch.
- Finished batches occupy their slot until collected.
- No cancellation or refunds.
- Collection never happens automatically.
- One transaction can collect every finished batch.
- A player may brew different drinks simultaneously.

### Brew duration

```text
duration = ceil(baseDuration × breweryTimePercent / 100)
```

The duration and recipe are snapshotted when the batch starts. Later upgrades do not shorten existing batches.

### Inventory limits

| Resource | Limit |
|---|---:|
| Each ingredient | 10,000 |
| Each finished drink | 10,000 |
| Customers | Determined by tables |
| Active serving rounds | 1 |

Reject purchases that would exceed an ingredient limit. Reject collection if the entire selected collection would exceed drink storage; do not discard excess drinks.

---

## 6. Customers

### Arrival schedule

Customer arrival intervals depend on table level.

The next arrival height is stored explicitly. At an arrival opportunity:

- If space exists, create one customer.
- If full, discard that arrival.
- Advance the next arrival height regardless.

Upgrading tables resets the next arrival to:

```text
currentHeight + newArrivalInterval
```

It does not produce retroactive customers.

### Customer types

Customer selection is deterministic from a domain-separated hash of:

```text
playerAddress, scheduledArrivalHeight, customerSequence
```

This randomness is public and predictable; it is for variety, not security.

| Customer | Weight | Preferred drink | Patience | Preferred-drink bonus |
|---|---:|---|---:|---:|
| Miner | 40% | Ale | 60 blocks | +1 coin |
| Beekeeper | 25% | Mead | 90 blocks | +2 coins |
| Bard | 20% | Berry wine | 75 blocks | +3 coins |
| Traveler | 15% | Any drink | 75 blocks | +1 coin |

Customers accept any unlocked drink. Preferences change bonuses, not eligibility.

For each customer roll:

```text
r = hashValue mod 100
0–39   → Miner
40–64  → Beekeeper
65–84  → Bard
85–99  → Traveler
```

### Departure

An unreserved customer departs when:

```text
currentHeight >= arrivalHeight + patience
```

A customer reserved by an active serving round stays until that round resolves or expires.

Expired customers do not reduce permanent reputation. They simply represent lost sales.

---

## 7. BOUNCE serving game

### Player experience

1. Choose a waiting customer.
2. Choose one available drink.
3. Open a serving round.
4. Watch a mug move along a bar numbered **0–100**.
5. Tap **Serve**.
6. The client submits the mug’s displayed position as an integer.
7. The chain calculates accuracy, tips, and combo progress.

Suggested visual feedback:

- **Perfect:** golden foam burst and bell.
- **Great:** cheerful toast.
- **Good:** satisfied nod.
- **Scrape:** mug rattles against the counter.
- **Spill:** a tiny gnome mop appears.

### Opening a round

`OpenServe(customerID, drinkType)`:

- Verifies the customer exists and is not expired.
- Verifies the drink is unlocked and in inventory.
- Consumes one mug immediately.
- Reserves the customer.
- Increments the player’s serving nonce.
- Records the opening height.
- Snapshots applicable reputation and seasonal modifiers.

A consumed mug is not refunded on expiration. This prevents free retries.

A round opened at height `H` can resolve at:

```text
H + 1 through H + 8, inclusive
```

At `H + 9`, it expires.

### Deterministic moving target

Use a canonical, domain-separated hash:

```text
seed = Hash(
  "GTK/BOUNCE/V1",
  chainID,
  gameRealmPath,
  canonicalPlayerAddress,
  openingHeight,
  serveNonce
)

phase = Uint64FromHash(seed) mod 80
x     = (phase + 3 × (resolutionHeight - openingHeight)) mod 80

targetCenter =
  10 + x        if x <= 40
  10 + (80 - x) otherwise
```

The target moves between **10 and 50**, then shifts into the full bar range using a second seed bit:

```text
if seedBit == 1:
    targetCenter = 100 - targetCenter
```

Thus each round uses either the lower or upper half of the bar, with the target moving by at most three positions per block.

The UI previews the target for the latest observed height and visibly indicates that inclusion in a later block can move it.

> The authoritative height is the transaction’s execution height, never a height supplied by the client.

### Accuracy

```text
distance = abs(submittedTiming - targetCenter)
```

| Band | Distance | Base tip | Service outcome | Combo |
|---|---:|---:|---|---|
| Perfect | 0–3 | 6 coins | Successful sale | Increase |
| Great | 4–8 | 4 coins | Successful sale | Increase |
| Good | 9–15 | 2 coins | Successful sale | Increase |
| Scrape | 16–25 | 0 | Successful sale | Reset |
| Spill | 26–100 | 0 | No sale revenue | Reset |

A spill consumes the drink and removes the customer, but earns no sale coins, reputation progress, or seasonal score.

### Combo multiplier

Successful Good-or-better results increase the streak before calculating the current tip.

| New streak | Tip multiplier |
|---|---:|
| 1–2 | ×1.00 |
| 3–5 | ×1.25 |
| 6–9 | ×1.50 |
| 10+ | ×2.00 |

```text
tip = floor(baseTip × multiplierNumerator / 100)
```

Use integer numerators `100`, `125`, `150`, and `200`.

A Scrape, Spill, or expired round resets the streak. Opening the next round more than 60 blocks after the last successful resolution also resets it.

### Sale payout

For a successful sale:

```text
payout =
    drinkBasePrice
  + preferredDrinkBonus
  + reputationBonus
  + calculatedTip
  + applicableEventCoinBonus
```

No preference bonus applies when the drink does not match, except that Travelers match any drink.

### Important security limitation

**Deterministic does not mean uncomputable.**

The chain can guarantee that:

- The submitted timing is within `0–100`.
- The target is calculated correctly.
- The player owns the mug.
- The customer and round are valid.
- Rewards are paid exactly once.

It **cannot prove that the player physically tapped at the displayed moment**. A script can calculate the public target and submit an optimized timing value.

Consequently:

- BOUNCE is a casual, chain-verified scoring interaction—not proof of human reflexes.
- No real-money prizes should depend on timing accuracy.
- Competitive scoring caps timing’s contribution.
- Client animation, obfuscation, and public hashes must not be advertised as anti-bot protections.

Commit–reveal can prevent changing a committed choice, but does not by itself prove human timing or make predictable block heights secret.

---

## 8. Upgrades

Upgrades are permanent and purchased sequentially.

### Tables

| Level | Upgrade cost | Customer capacity | Arrival interval |
|---|---:|---:|---:|
| 1 | Starting | 4 | 12 blocks |
| 2 | 90 | 6 | 11 blocks |
| 3 | 260 | 8 | 10 blocks |
| 4 | 650 | 10 | 9 blocks |
| 5 | 1,500 | 12 | 8 blocks |

Table upgrades primarily reduce missed arrivals and make short visits more productive.

### Brewery

| Level | Upgrade cost | Slots | Brew-time percentage | Unlock |
|---|---:|---:|---:|---|
| 1 | Starting | 1 | 100% | Ale |
| 2 | 140 | 2 | 95% | Mead |
| 3 | 420 | 3 | 90% | Berry wine |
| 4 | 1,100 | 4 | 80% | — |
| 5 | 2,600 | 5 | 70% | — |

Examples at Brewery 5:

- Ale: 21 blocks.
- Mead: 63 blocks.
- Berry wine: 126 blocks.

### Reputation

Reputation upgrades require both coins and lifetime successful sales.

| Level | Name | Cost | Required lifetime successful sales | Bonus per successful sale |
|---|---|---:|---:|---:|
| 1 | Questionable Shed | Starting | 0 | 0 |
| 2 | Local Watering Hole | 120 | 15 | +1 |
| 3 | Adventurer Favorite | 360 | 60 | +2 |
| 4 | Famous Foam House | 950 | 180 | +3 |
| 5 | Legendary Gnome Tavern | 2,200 | 400 | +4 |

Reputation bonuses are flat, not multiplicative.

### Strategic choices

- **Tables first:** fewer lost customers.
- **Brewery first:** higher production and recipe variety.
- **Reputation first:** stronger margins from existing production.
- **Ale specialization:** fastest ingredient turnover.
- **Wine specialization:** better profit per batch, slower replenishment.
- **Mixed menu:** more preference bonuses and easier quests.

---

## 9. Daily quests

Each player receives three daily quests. They are selected deterministically from the player address and `dayID`, with one quest from each category.

Quest assignment uses the brewery level at the player’s **first interaction that day**, then remains fixed for that day.

### Category A: Hospitality

| Quest | Target | Reward |
|---|---:|---:|
| Open for Business | 8 successful sales | 20 coins |
| Happy Regulars | 5 preference-matched sales | 25 coins |
| Busy Counter | 12 successful sales | 30 coins |

### Category B: Craft

| Quest | Target | Reward |
|---|---:|---:|
| Fresh Kettles | Collect 3 batches of any drink | 20 coins |
| House Special | Collect 2 batches of highest unlocked recipe | 25 coins |
| Stock the Cellar | Collect 5 batches of any drink | 30 coins |

### Category C: BOUNCE

| Quest | Target | Reward |
|---|---:|---:|
| Steady Hands | 5 Good-or-better results | 20 coins |
| Nice Slide | 3 Great-or-better results | 25 coins |
| Foam Artist | 2 Perfect results | 30 coins |

### Completion rules

- A quest can be claimed once.
- Completing all three grants **25 additional coins and 40 seasonal points**.
- Progress does not carry into the next day.
- Unclaimed rewards expire at the day boundary.
- Lifetime counters do not count retroactively.
- Tutorial rewards cannot satisfy quest conditions.
- Quest progress is updated only by validated game actions.

Display “blocks remaining” alongside estimated wall-clock time.

---

## 10. Seasonal events

A season lasts **604,800 blocks**, approximately one week under the design assumption.

Permanent tavern progression persists. Seasonal score and event progress reset.

### Rotating festival schedule

```text
seasonID mod 3:
0 → Honey Moon Festival
1 → Berry Bard Jubilee
2 → Foam & Stone Fair
```

| Festival | Featured drink | Coin bonus on successful featured sale |
|---|---|---:|
| Honey Moon Festival | Mead | +2 |
| Berry Bard Jubilee | Berry wine | +2 |
| Foam & Stone Fair | Ale | +1 |

The active festival at **round opening** is snapshotted, including which season receives the resulting score.

### Festival objectives

Each season has three nonrepeatable milestones:

| Objective | Target | Reward |
|---|---:|---|
| Festival Host | 40 successful sales of any drink | 80 coins |
| Local Specialty | 30 successful featured-drink sales | 120 coins |
| Beloved Establishment | 75 preference-matched sales | 100 coins + seasonal cosmetic |

Cosmetics are nontransferable unlocks. Examples:

- Honey-colored lanterns.
- A berry-purple bar runner.
- A stone tankard sign.

### Accessibility for new taverns

A player who has not unlocked the featured drink can still:

- Earn normal seasonal score.
- Complete Festival Host.
- Complete Beloved Establishment.
- Progress toward the relevant brewery unlock.

No festival changes ingredient prices or invalidates existing stock.

---

## 11. Leaderboard and competitive scoring

### Seasonal score

Only the first **100 successful sales per game day** award sale-based seasonal score.

Each eligible sale grants:

| Component | Points |
|---|---:|
| Successful sale | 5 |
| Preferred drink | +2 |
| Great result | +1 |
| Perfect result | +2 instead of Great’s +1 |

Combo multipliers do not multiply score.

Daily completion bonuses add 40 points outside the sale cap.

This makes hospitality more important than mechanically perfect inputs.

### Tiebreakers

1. Higher seasonal score.
2. More preference-matched sales among score-eligible sales.
3. Earlier block at which the final score was reached.
4. Canonical address ordering.

### Leaderboard views

- Current seasonal ranking.
- Previous season’s final top 100.
- Lifetime successful sales.
- Lifetime coins earned, excluding starter grants, quests, and rescue grants.

“Lifetime coins earned” measures service income, not current coin balance.

### On-chain storage

Maintain a bounded, ordered top-100 list:

- Update only when a player’s score changes.
- At most 100 entries examined per update.
- Store previous-season top-100 snapshots.
- Compute full historical rankings off-chain from events if desired.

Season finalization occurs lazily on the first relevant interaction after the boundary. Freeze the completed leaderboard **before** applying a new-season score.

No full-player scan is required.

### Competition limits

Daily caps reduce unlimited grinding but do not establish one-person-one-account. Multi-address play remains possible without an external identity system.

Initial rewards should therefore be cosmetic recognition, not economically valuable prizes.

---

## 12. First three-minute demo

The initial session is deliberately generous.

### Blocks 0–15: “Welcome, Keeper!”

- Create tavern.
- Receive starting inventory.
- Serve the two initial customers.
- Start an ale batch.
- See the first combo.

**Tutorial step reward:** 10 coins for the first successful sale.

### Blocks 15–45: “Fresh Foam!”

- More customers arrive every 12 blocks.
- Collect the first ale batch at block 30.
- Buy ingredients through a recipe-sized shortcut.
- Start the next batch.

**Tutorial step reward:** 15 coins for the first collected batch.

### Blocks 45–100: “Make It Yours”

- Serve another few customers.
- Purchase Tables 2 or Brewery 2.
- If Brewery 2 is selected, start the first mead batch.

**Tutorial step reward:** 20 coins for the first upgrade.

### Blocks 100–180: “One More Round”

- Finish the Hospitality quest if enough customers were served.
- Collect more ale.
- See a festival objective advance.
- Open the leaderboard.

**Tutorial completion reward:** 20 coins after all three tutorial steps.

Tutorial grants total **65 coins**, are claimable once per tavern, and do not award seasonal score.

The demo is forgiving: even several spills leave enough starter resources to continue.

---

## 13. One-week progression

These are pacing targets, not guaranteed earnings.

| Period | Expected milestone |
|---|---|
| First session | First upgrade and understanding the core loop |
| Day 1 | Brewery 2, Tables 2, Reputation 2 |
| Days 2–3 | Brewery 3 and berry wine |
| Days 3–5 | Level 3–4 upgrades and a preferred production strategy |
| Days 5–7 | First level-5 investment or festival cosmetic |
| Next season | Faster opening, new festival emphasis, fresh rankings |

A typical long-term rhythm:

1. Visit for two to five minutes.
2. Collect finished batches.
3. Serve available customers.
4. Restock and queue production.
5. Finish or advance quests.
6. Choose an upgrade.
7. Return later.

Fast brewing supports active sessions; persistent finished batches support casual returns.

---

## 14. Economy and recovery

### Sources

- Successful sales.
- Tips.
- Tutorial grants.
- Daily quests.
- Festival milestones.
- Limited rescue grants.

### Sinks

- Ingredients.
- Table upgrades.
- Brewery upgrades.
- Reputation upgrades.
- Spilled or abandoned drinks.

### Rescue grant

Once per game day, a player may claim **8 coins** if all are true:

- Coin balance is below 8.
- No finished drinks are owned.
- No brewing batches exist.
- No serving round is active.
- Current ingredients cannot produce any unlocked recipe.

Eight coins buys one ale batch.

Rescue grants:

- Do not count as earned income.
- Do not award score.
- Cannot be transferred.
- Are checked entirely on-chain.

### Balance observation

At base prices:

| Drink | Cost per mug | Base profit per mug before tips |
|---|---:|---:|
| Ale | 2.67 | 3.33 |
| Mead | 4.67 | 7.33 |
| Berry wine | 6.67 | 11.33 |

Ale offers the strongest early production speed; premium drinks offer stronger per-customer value. Tips are especially valuable for ale, while higher reputation improves every recipe.

---

## 15. On-chain architecture

### Suggested package separation

```text
game/types       Shared enums and immutable definitions
game/rules       Recipes, prices, scoring, upgrade tables
game/hash        Canonical deterministic derivation helpers
tavern realm     Authoritative persistent player state and entrypoints
```

Use the target Gno.land release’s supported caller, block-height, hashing, and persistent-collection facilities. Confirm exact APIs against that release rather than assuming ordinary Go libraries are available.

### Player state

```go
type Player struct {
    Address              string
    TavernName           string
    Coins                int64

    Ingredients          [4]int64
    Drinks               [3]int64

    TablesLevel          int
    BreweryLevel         int
    ReputationLevel      int

    BrewSlots            []BrewBatch
    Customers            []Customer
    ActiveServe          *ServeRound

    ServeNonce           uint64
    CustomerSequence     uint64
    Combo                int
    LastResolvedHeight   int64
    LastOpenHeight       int64

    LastSyncHeight       int64
    NextArrivalHeight    int64

    LifetimeSales        int64
    LifetimeServiceCoins int64

    Daily                DailyState
    Seasonal             SeasonalState
    TutorialFlags        uint64
    CosmeticFlags        uint64
}
```

Supporting records store:

- Batch recipe and finish height.
- Customer identity, type, arrival height, and expiration.
- Round customer snapshot, drink, opening height, nonce, and modifier snapshots.
- Daily quest definitions, progress, and claim flags.
- Seasonal score and event milestone flags.

### Public mutations

| Entry point | Purpose |
|---|---|
| `CreateTavern(name)` | Initialize a tavern |
| `BuyIngredients(kind, amount)` | Buy stock |
| `StartBrew(recipe, slot)` | Consume ingredients and start a batch |
| `CollectBrews()` | Collect all completed batches atomically |
| `OpenServe(customerID, drink)` | Consume a mug and reserve a customer |
| `ResolveServe(roundNonce, timing)` | Calculate result and settle once |
| `Upgrade(kind)` | Purchase the next upgrade |
| `ClaimDailyQuest(questID)` | Claim a completed quest |
| `ClaimDailyCompletion()` | Claim the three-quest bonus |
| `ClaimFestivalMilestone(id)` | Claim a completed event objective |
| `ClaimRescue()` | Apply recovery rules |

Read views should expose the player, recipes, upgrades, projected customer state, active round, quest progress, and leaderboards without requiring a mutation.

---

## 16. Validation and anti-cheat

### Authoritative validation

Every mutation must validate:

- Caller ownership.
- Initialization status.
- Enum and numeric ranges.
- Sufficient coins and inventory.
- Upgrade prerequisites.
- Slot availability.
- Customer validity.
- Round nonce and lifecycle.
- Current execution height.
- Reward eligibility and claim status.
- Arithmetic overflow and storage bounds.

No entry point accepts a client-provided payout, target center, brew completion time, score, reputation increment, or quest completion flag.

### Settlement order

For `ResolveServe`:

1. Authenticate caller.
2. Synchronize relevant state.
3. Verify round nonce and resolution window.
4. Validate timing range.
5. Derive target from authoritative inputs.
6. Calculate outcome using snapshotted modifiers.
7. Mark the round settled and remove the reserved customer.
8. Apply coins, counters, quests, and score.
9. Emit a result event.

All steps are atomic. A failed transaction leaves no partial settlement.

### Additional protections

| Risk | Mitigation |
|---|---|
| Replay a successful round | Monotonic nonce and single-use active round |
| Retry until perfect | Mug consumed when opening; no refund |
| Forge brewing progress | Chain height and stored finish height |
| Duplicate claims | Persisted claim flags |
| Infinite offline simulation | 120-block lookback |
| Unbounded collections | Fixed inventory, customer, and brewing-slot caps |
| Arbitrary leaderboard growth | Bounded top-100 index |
| Name-based UI attacks | Length limits, escaped rendering, no raw HTML |
| Predictable customer rolls | Accept predictability; never treat rolls as secure randomness |
| Automated BOUNCE input | Explicitly not prevented; limit competitive importance |
| Multi-account farming | Nontransferable currency and nonfinancial rewards |

Prefer avoiding external callbacks in reward settlement. If later integrations introduce cross-realm calls, audit ordering and reentrancy assumptions specifically.

---

## 17. Front-end presentation

### Main tavern screen

- **Top:** coins, reputation, current season, leaderboard rank.
- **Left:** brewing slots with block countdowns.
- **Center:** customer tables and patience indicators.
- **Bottom:** ingredient shop and recipe shortcuts.
- **Right:** daily quests and festival objectives.
- **Overlay:** BOUNCE counter when serving.

### UX requirements

- Always display authoritative balances after confirmation.
- Distinguish pending actions from confirmed actions.
- Show block countdowns, with approximate seconds as secondary text.
- Disable duplicate submission while a transaction is pending.
- Preserve the current round after a refresh.
- Explain expired rounds rather than silently removing them.
- Include a reduced-motion BOUNCE display.
- Never show an unconfirmed perfect hit as final.

Network inclusion delay is part of the experience; the target preview must not imply frame-perfect execution guarantees.

---

## 18. Testing and launch criteria

### Unit tests

- Recipe costs and outputs.
- Brew duration rounding.
- Every scoring-band boundary.
- Every combo threshold.
- Customer expiration boundaries.
- Round validity at `H`, `H+1`, `H+8`, and `H+9`.
- Preference and reputation payouts.
- Storage-cap handling.
- Daily and seasonal boundaries.
- Rescue-grant eligibility.

### Invariant and property tests

- Coins and inventories never become negative.
- A mug cannot settle twice.
- A customer cannot be served twice.
- Quest rewards cannot be claimed twice.
- Upgrade levels cannot skip.
- Client inputs cannot directly set score or payouts.
- Synchronization work remains bounded after arbitrarily long inactivity.
- Score stays within the documented daily maximum.
- Upgrades do not alter existing batch finish heights.
- Previous-season rounds settle into the snapshotted season without reopening its finalized leaderboard; if finalization has occurred, they award economic rewards but no late leaderboard changes.

### Boundary policy

To keep finalization unambiguous, **do not allow opening a round during the final eight blocks of a season**. Show a brief “Festival closing—last call complete” message.

This guarantees that every valid round can resolve before the season boundary. A round not resolved by then expires normally.

### Launch success criteria

- A first-time player can make a successful sale in under 30 seconds.
- A three-minute session contains brewing, serving, and an upgrade decision.
- A returning player can resume without losses beyond missed customers.
- Every payout is reproducible from on-chain state.
- The UI and documentation clearly disclose deterministic BOUNCE’s automation limitations.

---

## 19. Final game identity

**Pocha Tycoon: God of Drinking Games** is a hospitality-and-production game with a playful serving ritual—not a reflex contest secured by secret blockchain randomness.

Its durable appeal comes from:

- Building a tiny tavern into a famous destination.
- Choosing what to brew and when.
- Matching drinks to customers.
- Chasing a satisfying serving streak.
- Completing manageable daily goals.
- Returning for a new weekly festival.

> **“Small keeper. Big mugs. Legendary hospitality.”**

---

## 20. Fun systems addendum (implemented 2026-12-04)

Five serving-loop systems plus side games and party games were added to
the realm. All derive deterministically from block height + caller
address; no client trust and no secret-randomness claims. Existing
economy numbers are unchanged except where noted.

### Golden Hour
Blocks with `height % 1800 ∈ [900, 1080)` (180 blocks ≈ 3 minutes every
30 minutes): tips ×2 for rounds **opened** in the window (snapshotted
at open, like reputation/festival modifiers). Render shows the active
window's remaining blocks or the countdown to the next one, so players
can time round opens.

### VIP customers
10% of arrival slots are VIPs (hash-derived per slot). A VIP wants one
specific drink (ale 50%, mead 30%, berry wine 20%), pays **3× the menu
price**, and waits **half** the normal patience (minimum 30 blocks).
Serving the wanted drink counts as preference-matched; a Perfect serve
on a VIP adds **+2 combo** instead of +1.

### Combo milestones
Reaching combo **5 / 10 / 20** pays **15 / 40 / 100** bonus coins, once
per streak (a bitmask resets whenever the combo resets: scrape, spill,
expiry, or 60-block idle). Crossing a threshold via a VIP +2 jump still
pays. Best combo is recorded per tavern and shown in Render.

### Today's Special
One drink per game day (`day % 3`: ale → mead → berry wine) earns
**+50% of its menu price** per sale (ale +3, mead +6, berry +9),
snapshotted at round open. Stacks with festival and VIP pricing (the
special bonus is always 50% of the base menu price, not of the VIP
tripled price).

### Bounce difficulty scaling
Past combo 10 the target zone narrows: shrink
`s = min((comboAtOpen − 10) / 5, 3)`; bands become
Perfect ≤ max(1, 3−s), Great ≤ max(Perfect+2, 8−2s),
Good ≤ max(Great+3, 15−3s), Scrape ≤ max(Good+4, 25−4s).
Combos ≤10 keep the original 3/8/15/25 bands; Perfect never requires
better than distance 1. Difficulty is fixed by the combo at round open
and displayed in Render.

### CHUG DUEL
Speed-drinking versus against 4 rival gnomes (Pip the Quick, Marta
Foambeard, Old Bramble, Grimjaw the Bottomless; base pace 45/60/75/90
taps per 10 blocks). `StartDuel(rivalID)` opens; `ResolveDuel(taps)`
settles in blocks H+1..H+12. The submitted tap count is capped at
**12 taps per elapsed block** — the chain cannot verify physical taps,
only that the count is plausible for the window; the rival score
(base pace scaled by elapsed blocks, ±10 hash variance) derives from
block data. Win pays 30/60/120/250 coins + 10/20/35/60 season score;
losing pays 5 consolation coins; 300-block cooldown; beating a rival
unlocks the next tier.

### Side games (Games corner)
Popular overseas casual formats adapted to the tavern theme. In-game
coins only; every game carries a documented house edge (expected
return under optimal play where relevant), so they are entertainment,
not a coin farm. Bets are 5/10/25 coins; all resolve in H+1..H+8.

- **Lucky Barrel Slots** — 3 reels, weights (of 100): empty barrel 32,
  mug 22, hops 17, honey 12, berry 8, gem 5, golden gnome (wild) 4.
  Any pair 2×; triples mug 5× / hops 8× / honey 12× / berry 20× /
  gem 50×; three golden gnomes 200×. Wilds complete the best triple
  or pair. **Expected return ≈93.6%.** Daily soft cap: gross slot
  winnings beyond **300 coins/day** convert to season score (1 pt per
  coin) instead of paying coins.
- **Gnome Dice** — player 2d6 vs rival 2d6 **+1 house die** (the
  documented house edge). Higher total wins 2×, doubles win 4×, tie
  refunds the bet. **Expected return ≈90.4%.** Win/loss/tie record is
  tracked per tavern.
- **High-Low Cards** — guess higher/lower on the next card (ranks
  1–13, ties lose). Cash-out ladder by streak: ×1.2 / 1.5 / 2 / 3 /
  4.5 / 6.5. The originally sketched ladder (1.5/2/3/5/8/12) returns
  ≈139% under optimal play — a coin farm — so the shipped ladder sits
  below fair cumulative odds at every rung (**optimal-play return
  ≈91.3%**). Cash-out requires at least one correct guess.

### Party games (AI 포차)
Classic Korean drinking games against AI gnome rivals — for coins,
not drinks. AI moves are deterministic functions of block data and
personality parameters, never hidden randomness.

**Rivals** (mistake rate = probability of a non-optimal move):

| Rival | Mistake rate | Profile |
| --- | ---: | --- |
| 고수 Master Gosu | 2% | Optimal key-number play |
| 허당 Clumsy Heodang | 25% | Sloppy |
| 승부욕 Competitive Seungbu | 10% | Rematch bonus: win pays +50% per consecutive loss vs them (cap +150%) |
| 얄미운 Sly Yalmi | 8% | Bluffs: 20% slow-play (plays 1 instead of the optimal 3) |
| 초보 Newbie Chobo | 35% | Beginner |

**31 Game (베스킨라빈스31)** — players alternately say 1–3 numbers; whoever
says 31 loses. The AI replies in the same call, targeting key numbers
2, 6, 10, …, 30 (optimal move = land on the next key), deviating by
its mistake rate. Taking a key number raises the AI's 취기 (+4%
mistake each, cap +20% within the match). Win pays 2× bet + season
score by rival (30/10/20/25/5).

**Up-Down (병뚜껑)** — guess the hidden number 1–50 in at most 8
guesses. The target is fixed at game start under a commit hash
`hash(target, salt)` stored on-chain and revealed at game end.
Honest limitation: on-chain state is public and the target derives
from public inputs, so a determined player can recompute it; the
commit proves the target never moved, it does not keep it secret.
Bets stay capped at 25 and the game is casual. Rewards: ≤3 guesses
5×, ≤5 guesses 3×, ≤7 guesses 2×, 8 guesses 1× (stake back).

**369** — numbers count up; clap once per 3/6/9 digit (33, 36, 39, 63,
66, 69, 93, 96, 99 need two claps). The player handles odd turns, the
AI (rotating rival) even ones, fumbling by its mistake rate. A wrong
clap loses; an AI fumble wins. Payout grows with numbers survived:
bet + 2 coins per 10 numbers, +50 bonus at 50+, surviving to 99 wins
outright. Score: 10 + 2 per 10 numbers (+20 at 50+).

**취기 (drunkenness)** — per-tavern 0–5. Losing a party game +1,
winning −1 (min 0). At 5 the tavern rests: party games lock for 600
blocks, then 취기 resets to 2. One party game may be active at a time
across all party games.

## 21. Management + parity games addendum (implemented 2026-12-04)

The game is now a management game at its core: sell drinks, win
games against customers, earn coins, and open chain stores (체인점).
A Render-projection bug found in playthrough #2 is also fixed here.

### Render projection fix

`projectedCustomers` previously appended simulated arrivals without
expiring them, so after idle time the tavern page showed phantom
customers with negative "Leaves in" timers and fresh arrivals never
entered the view. Both the projection and `syncCustomers` now treat
a simulated arrival whose patience window has passed as departed:
it consumes its sequence number (so projection and sync assign
identical seqs) but does not occupy a table slot. Displayed timers
are additionally clamped at 0. Covered by
`TestRenderProjectionExpiry` and `TestProjectionFreesExpiredSlots`.

### Chain stores

`OpenStore()` opens the next store (max 30). Store *n* costs
**200 × n^1.6 coins** (rounded; tabulated in code — store 2 = 606,
3 = 1,160, 5 = 2,627, 10 = 7,962, 20 = 24,137, 30 = 46,177) and
requires a **season score ≥ 50 × n** (the reputation gate). Rival
shop owners — the CHUG DUEL ladder — hold districts: opening stores
**5 / 10 / 20 / 30** additionally requires beating duel rivals
**1 / 2 / 3 / 4** (ids 0–3). Pending chain income settles inside
`OpenStore` before the purchase, so a new store never earns for days
before it opened.

Venue tiers by store count: 1 포장마차 (street stall) · 3 동네 술집
(neighborhood pub) · 5 이자카야 (izakaya) · 10 감성 주점 (mood
tavern) · 20 루프탑 바 (rooftop bar) · 30 프랜차이즈 본사
(franchise HQ).

**Passive income.** Every store beyond the first pays per game day
(86,400 blocks), by store index: stores 2–3 pay 8/day each, 4–5 pay
14, 6–10 pay 22, 11–20 pay 35, 21–30 pay 55 (a full 30-store chain
earns 1,054/day). Income accrues lazily: `ClaimChainIncome()` pays
whole days since the last settlement × the current daily rate,
**capped at 7 days** of accrual (older days are forfeited at
settlement — claim at least weekly). Render shows store count,
venue tier, pending income, and the next store's cost and gates.

### Customer tiers

The crowd upgrades with the chain:

| Stores | Tier | Price | Patience | VIP arrivals |
| ---: | --- | ---: | ---: | ---: |
| 1–2 | 학생 Student | ×1.0 | ×1.0 | 10% |
| 3–5 | 직장인 Worker | ×1.5 | ×0.9 | 10% |
| 6–10 | 연예인 Celebrity | ×2.5 | ×1.0 | 15% |
| 11+ | 재벌 Chaebol | ×4.0 | ×0.8 | 20% |

The price multiplier applies to the drink price component of a
serve payout and stacks multiplicatively with the VIP 3× (price =
⌊menu × tier%⌋, then ×3 for VIPs). Today's Special scales with the
tier too (⌊menu × tier% / 200⌋ — 50% of the tier-scaled price).
Tips keep only the combo and Golden Hour multipliers; reputation,
preference, and festival bonuses stay flat. All divisions round
down. The tier is snapshotted at round open. Patience is evaluated
against the current store count, so opening stores can shorten the
wait of seated customers — richer crowds are less patient. At tier
×1.0 every payout matches §20 exactly; no prior numbers changed.

### Parity party games (from the AI 포차 source)

**아파트 (Apartment)** — 8 hands stack up (yours ×2, three AI
rivals ×2, seats rotating by match). `StartApartment(bet)` opens;
`ResolveApartment()` in H+1..H+8 derives the shuffled stack and the
target floor (5–28) from the resolve block. Floors count cyclically
up the stack; whose hand lands on the target floor loses. Your hand
hit: lose the bet, 취기 +1. An AI hand hit: win **2× bet + 15
score**. Expiry loses the bet and adds 취기 +1. The player holds
2 of 8 hands, so the base win chance is 75% before timing choice —
the resolve block is the player's only lever, and every input is
public, keeping the honesty standard.

**훈민정음 (Hunminjeongeum)** — the initial-pair word game. The
realm seeds a dictionary set (word → pair) at init with the source
dictionary: 5 pairs (ㄱㅅ 58 words, ㅅㄱ 67, ㅂㅅ 70, ㄷㅅ 53, ㅈㅅ
75). `StartHunmin(bet)` picks a pair and rival from block data.
`SubmitWord(word)` validates membership and novelty — invalid or
duplicate words fail the transaction and may be retried. The AI
then replies with an unused dictionary word, failing when none
remain or on its personality mistake roll; an AI failure pays
**2× bet + the rival's score prize**. You must answer within **120
blocks** of the last exchange; submitting after the deadline
settles the match as a timeout loss (취기 +1), so an abandoned match
can always be closed.

**딸기게임 (Strawberry)** — each round shows a target count (1–5,
block-derived). `SubmitBerry(taps)` in H+1..H+8 must match the
target exactly; any other count loses immediately. On an exact
count the AI must also survive the round (personality mistake
roll). An AI fumble — or surviving all **10 rounds** — wins
**3× bet + 15 score**. Round expiry loses the match (취기 +1).

All three games share the party-game rules: one active party game
at a time, 취기 +1 on loss / −1 on win, lockout at 5.

## 22. Identity stability + combo snapshot (playthrough #3 fixes)

Playthrough #3 found that a customer's seq/identity drifted as block
height advanced: seqs were issued only to arrivals that found a free
slot under the current height's filtering, and identity hashed
(arrival, seq), so the same seq denoted different customers at
different heights (e.g., seq59 Miner/ale at one render, Bard/berry
25 blocks later). Serving still worked — projection and sync agreed
at equal heights — but a player acting on a stale Render could serve
a different customer than displayed.

Fix: **seq is the arrival index**. Every arrival step consumes the
next index whether or not the customer is seated, and identity
(type, VIP roll, wanted drink) hashes only (tavern, index), so an
arrival's seq, type, preference, and arrival block never change.
Slot occupancy still resolves at the evaluation height — an arrival
is seated when it is within its patience and a slot remains after
earlier arrivals; departed arrivals consume their index but hold no
slot (the §21 projection fix is preserved). Because the unexpired
pool only shrinks as height grows, a seated customer stays seated
until they depart: a stale seq either still denotes the same seated
customer or is cleanly rejected as departed. Sync and projection now
share one simulation function. Covered by
`TestCustomerIdentityStability` and `TestStaleServeKeepsIdentity`.

The same playthrough noted the combo idle reset was evaluated at
resolve time while the judgement bands used the open-time combo, so
after an idle gap the bands and the tip multiplier referenced
different combo values. The reset now lands at round open:
`ComboAtOpen` is the post-reset snapshot, and both the bands and the
tip multiplier (via snapshot + increment) derive from it. Render
shows the effective (post-reset) combo when no round is active.
Covered by `TestComboSnapshotConsistency`.

Deploy gas guidance was also updated from playthrough #3
measurements: deploy 331,564,427 gas / 780,460 storage bytes →
`addpkg` gas-wanted 400M; serve calls 30M; party-game calls ~20M
(30M covers all). See README "How to deploy".