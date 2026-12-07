# Changelog

## Realm v2 display profile — names in rankings

- `Register(name, gender)` now stores the keeper's chosen display
  name and gender (0 unspecified, 1 female, 2 male). Rankings show
  the name with the address shortened (`g1abcd…wxyz`) as secondary
  text instead of the raw address; `SetTavernName(name)` renames.
  Names are validated (1–32 runes, no control characters) and
  markdown-escaped at render. Display only — no game rule reads
  either field. Tests: 74/74 pass.
- Render overview and leaderboard pages carry a support contact
  line (81kkll9@gmail.com).

## Realm v2 (security hardening) — implemented in `realm-v2/`, not yet deployed

Deployment is gated on the v1 package being enabled on Onyx and
smoke-tested live. v2 ships at the new package path
`gno.land/r/<address>/tavern/v2` and needs fresh approver enablement.
The deployed v1 realm under `realm/` is unchanged.

The game economy is unchanged: prices, payouts, the 30% developer /
70% season prize-pool split, rankings, and shop prices are identical
to v1. `BuyItem`/GNOT payments remain out of scope until this
hardening is live; v2 contains no GNOT movement.

### Randomness model (commit-reveal + entropy checkpoints)

- Every chance outcome now derives from a seed that does not exist
  when the player commits: `gameSeed(domain, secret, targetEpoch,
  address, nonce)` mixes the player's revealed secret with an
  entropy checkpoint recorded after the game opened.
- Entropy checkpoints: every mutating call mixes the caller and
  height into a global accumulator (`mixEntropy`); the first call in
  each 16-block epoch snapshots the accumulator into a 64-epoch ring.
  A game opened at height H settles from epoch `H/16 + 1`, so the
  checkpoint is fixed by other players' intervening transactions and
  cannot be ground by choosing a resolve block.
- Games open with `CommitOf(secret)` for a client-generated secret;
  reveals verify the commit (`requireCommit`). Abandoning a game
  past the 96-block reveal window forfeits the bet (or the gacha
  ticket), so there is no free redraw.
- Settling before the checkpoint exists panics with a wait message
  instead of scoring from incomplete inputs.

### Per-game fixes

- **BOUNCE serving**: `OpenServe(customer, drink, commit)` →
  `SubmitServeTiming(nonce, timing)` → `SettleServe(secret)`. The
  scored center is the public base center at the submit height plus
  a jitter in [-6, +6] from the commit-reveal seed, so a Perfect
  cannot be computed in advance. `ResolveServe` is removed.
- **Chug Duel**: `CommitDuelTaps(commit)` → `RevealDuel(secret,
  taps)`. The rival score derives from the seed (85–130% of base
  pace) and the tap cap is relative to the rival (115% of base pace
  for the elapsed window), so the v1 guaranteed-win path (submit the
  physical cap against a known maximum rival roll) no longer exists.
  `ResolveDuel` is removed.
- **Slots**: removed entirely from realm logic (`SpinSlots`,
  `ResolveSlots`, slot state, and daily slot-winnings tracking are
  deleted), matching the browser demo.
- **Dice**: `RollDice(bet, commit)` → `SettleDice(secret)`; both
  sides' dice derive from the seed. **High-Low**:
  `StartHighLow(bet, commit)` → `RevealHighLow(secret)`; the whole
  shoe is fixed by the seed at reveal. `ResolveDice` is removed.
- **Party games**: BR31, Up-Down, 369, Apartment, 훈민정음, and
  딸기게임 all take a commit at start and the secret on each
  reveal/play call. The Up-Down answer is recomputed from the seed
  and never stored, so it is not computable from public state. AI
  rolls derive from seed + turn, independent of the block a move is
  submitted in. 딸기게임 gains `RevealBerry(secret)` to fix the
  round targets before tapping.
- **Attendance gacha** (new on-chain): `DrawGacha(commit)` →
  `RevealGacha(secret)`. Tickets come only from attendance streaks
  (7-day streak +1, 30-day streak +5, credited in `syncDay`) and can
  never be bought. Prizes are in-game coins only — 5 (50%), 15
  (30%), 40 (12%), 100 (6%), 250 (2%) — with the tier fixed by the
  commit-reveal seed. No GNOT purchase or staking is involved.

### Caller identity

- `chain/runtime/unsafe` is no longer imported. `callerOf` requires
  `cur.IsCurrent()` and `cur.Previous().IsUser()`, and identifies
  the player as the previous realm's address. Realm-to-realm calls
  are rejected, so a third-party realm cannot act on a player's
  tavern inside a transaction signed for another purpose (confused
  deputy). A future GNOT payment entry point must additionally
  require `cur.Previous().IsUserCall()`; this is documented in
  `callerOf`.

### Render hygiene

- Reflected `tavern/<key>` path keys are markdown-escaped
  (`escapeMarkdown`), and keys that are not well-formed g1 addresses
  render as `(invalid address)` instead of reflecting the input.
  Leaderboard addresses are escaped as well.

### Compliance

- "Baskin Robbins 31" naming is replaced with "31 Game" throughout
  the realm (trademark hygiene from the compliance audit).

### Tests

- `gno test ./realm-v2`: 73/73 tests pass, including new regression
  tests for the gacha flow (streak tickets, checkpoint gate, wrong
  secret, expiry forfeit, prize table), the entropy-checkpoint gate,
  Render escaping/injection, and realm-to-realm caller rejection.
- Known test-harness note: Gno's `testing.SetRealm` is frame-scoped,
  so tests set the user realm in the test frame before registering.

### Residual risks (documented in the realm header)

- A validator who can order transactions within the checkpoint
  epoch retains bounded influence over which accumulator snapshot is
  recorded; the player's secret still prevents outcome prediction,
  and grinding requires forfeiting bets plus gas.
- Commit-reveal shifts trust to client secret handling: a lost
  secret forfeits the game after the reveal window. Clients must
  persist the secret until reveal.
- Tap counts in the duel remain client-reported within a plausible
  cap; the chain verifies plausibility and outcome secrecy, not
  physical tapping.

## Realm v1 — deployed on Onyx 2026-12-05

- Package `gno.land/r/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/tavern`,
  height 1631389, TX `DJRl1nNaK7totdNacvtQuBkQO4wgMp1bbGp492vI9Xg=`.
- Full management loop, BOUNCE serving, Chug Duel, casino corner
  (slots/dice/high-low), six Korean party games, chain stores,
  season leaderboard, gnoweb rendering. 72/72 unit tests.
- Package submitted and awaiting approver enablement on Onyx.
