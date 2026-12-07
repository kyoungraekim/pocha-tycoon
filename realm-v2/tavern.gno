package tavern

import (
	"chain/runtime"
	"strconv"
	"strings"

	"gno.land/p/nt/avl/v0"
)

// Pocha Tycoon: God of Drinking Games — an on-chain tavern management game for Gno.land.
//
// Players run a fantasy tavern: buy ingredients, brew drinks in batches of
// three mugs, serve waiting customers through the BOUNCE timing mini-game,
// complete daily quests and seasonal festival objectives, upgrade their
// tavern, and compete on a seasonal leaderboard.
//
// All coins are nontransferable game accounting units. No deposits are
// accepted and no payouts leave the game.
//
// Public actions (all take the realm as first argument):
//   Register(name, gender)                       create your tavern (name shown in rankings)
//   SetTavernName(name)                          rename your tavern
//   BuyIngredients("barley"|"hops"|"honey"|"berries", quantity)
//   StartBrew("ale"|"mead"|"berry")              one batch (3 mugs)
//   CollectBrews()                               collect every finished batch
//   OpenServe(customerSeq, drink, commit)        open a BOUNCE round
//   SubmitServeTiming(nonce, timing)             timing 0..100, committed blind
//   SettleServe(secret)                          score after entropy checkpoint
//   Upgrade("tables"|"brewery"|"reputation")
//   ClaimDailyQuest(0|1|2)                       hospitality/craft/bounce
//   ClaimDailyCompletion()                       all three quests done
//   ClaimFestivalMilestone(0|1|2)
//   ClaimRescue()                                stuck-player grant
//   StartDuel(rivalID)                           CHUG DUEL vs a rival gnome
//   CommitDuelTaps(commit) / RevealDuel(secret, taps)
//   RollDice(bet, commit) / SettleDice(secret)   Gnome Dice
//   StartHighLow(bet, commit) / RevealHighLow(secret)
//   GuessHighLow(higher) / CashOutHighLow()
//   StartBR31(rivalID, bet, commit) / PlayBR31(secret, count)  31 Game vs AI
//   StartUpDown(bet, commit) / GuessUpDown(secret, n)          Up-Down game
//   Start369(bet, commit) / Play369(secret, claps)             369 game vs AI
//   StartApartment(bet, commit) / SettleApartment(secret)      아파트 game
//   StartHunmin(bet, commit) / SubmitWord(secret, word)        훈민정음 game
//   StartBerry(bet, commit) / RevealBerry(secret) / SubmitBerry(taps)
//   DrawGacha(commit) / RevealGacha(secret)      attendance-ticket gacha
//
// Commit-reveal: every chance game takes commit = CommitOf(secret) at
// open (the client generates a random secret string) and the secret at
// reveal. Outcomes derive from the secret plus an entropy checkpoint
// recorded after the commit (see the entropy section), so no outcome
// is computable when the bet is placed and no resolve height can be
// ground. Abandoning a committed game forfeits the bet.
//   OpenStore()                                  open the next chain store
//   ClaimChainIncome()                           collect chain-store income
//
// Management: serve drinks and win games against customers to earn
// coins, then open chain stores (체인점, up to 30). Stores pay passive
// daily income and raise your customer tier (학생 → 직장인 → 연예인 →
// 재벌: higher prices, less patience, more VIPs). Rival shop owners
// (the CHUG DUEL ladder) lock districts: stores 5/10/20/30 require
// beating duel rivals 1/2/3/4 first.
//
// Time is block height (design assumption 1 block ≈ 1 second):
//   game day = 86,400 blocks, season = 604,800 blocks.
//
// Fun systems (all deterministic from block height + player address):
//   Golden Hour — blocks with height%1800 in [900,1080): tips ×2
//     (snapshotted when a round opens).
//   VIP customers — 10% of arrivals want one specific drink, pay 3× the
//     menu price, wait half as long; a Perfect VIP serve adds +2 combo.
//   Combo milestones — reaching combo 5/10/20 grants 15/40/100 bonus
//     coins once per streak; best combo is recorded per tavern.
//   Today's Special — one drink per game day (day%3) earns +50% of its
//     menu price per sale.
//   Bounce difficulty — past combo 10 the target zone narrows in steps
//     (see bandThresholds); Perfect never requires better than distance 1.
//
// v2 randomness model: a realm-global entropy accumulator is mixed on
// every mutating call and snapshotted into checkpoints every 16 blocks.
// A game opened in epoch e settles from checkpoint e+1 — entropy that
// did not exist when the bet and the player's secret-commit were made.
// The scored BOUNCE center is the public moving target plus a ±6 jitter
// from that checkpoint, and timing is committed before the checkpoint
// exists, so a script cannot guarantee Perfect. Residual honesty note:
// checkpoint entropy comes from transaction ordering and caller mix on
// this realm; a validator who can reorder transactions within a block
// has bounded influence, and grinding attempts cost gas plus forfeited
// bets. The chain guarantees correct scoring and single settlement; it
// cannot prove a human tapped at the displayed moment. Do not attach
// real-money prizes to timing outcomes without a stronger randomness
// source (e.g. a future block-hash or VRF facility).

const (
	blocksPerDay    int64 = 86400
	blocksPerSeason int64 = 604800
	offlineLookback int64 = 120

	startingCoins int64 = 180
	maxCoins      int64 = 1000000000000
	maxLifetime   int64 = 1000000000000000

	maxIngredients = 10000
	maxDrinksEach  = 10000
	maxPurchase    = 1000
	mugsPerBatch   = 3

	maxTablesLevel     = 5
	maxBreweryLevel    = 5
	maxReputationLevel = 5

	serveWindowBlocks int64 = 8 // resolve at H+1..H+8, expires at H+9
	minOpenInterval   int64 = 2
	comboIdleReset    int64 = 60
	scoreSalesPerDay        = 100
	leaderboardSize         = 100
	rescueGrant       int64 = 8
	rescueThreshold   int64 = 8

	// Golden Hour: height%goldenPeriod in [goldenStart, goldenStart+goldenLength).
	goldenPeriod int64 = 1800
	goldenStart  int64 = 900
	goldenLength int64 = 180

	vipChancePct = 10 // percent of arrivals that are VIPs

	// CHUG DUEL: resolve in blocks H+1..H+duelWindowBlocks; the tap cap is
	// duelTapsPerBlock per elapsed block (a physically plausible ceiling).
	duelWindowBlocks int64 = 12
	duelTapsPerBlock       = 12
	duelCooldown     int64 = 300
	duelConsolation  int64 = 5

	// Side games (in-game coins only). Bets are committed at open and
	// settled after the next entropy checkpoint (see entropy section).
	gameWindowBlocks int64 = 8

	// Entropy checkpoints: one snapshot per checkpointSpan blocks. A
	// game opened at height H settles from the checkpoint of epoch
	// H/checkpointSpan+1; the reveal window closes revealWindowBlocks
	// after open, after which the bet is forfeit.
	checkpointSpan     int64 = 16
	revealWindowBlocks int64 = 96

	// Chain stores: at most maxStores; passive income accrues per whole
	// game day and claims cap at chainClaimCapDays of accrual.
	maxStores               = 30
	chainClaimCapDays int64 = 7

	// 훈민정음: the player must answer within this many blocks of the
	// last exchange or the match is lost on timeout.
	hunminTurnWindow int64 = 120

	// 딸기게임: survive berryRounds rounds to win.
	berryRounds = 10
)

// Customer types.
const (
	custMiner = iota
	custBeekeeper
	custBard
	custTraveler
)

// Drinks.
const (
	drinkAle = iota
	drinkMead
	drinkBerry
)

// BrewJob is one brewing batch of three mugs.
type BrewJob struct {
	Drink int
	Ready int64
}

// Customer is a waiting patron. Seq is the customer's arrival index:
// every arrival step issues the next index whether or not the customer
// is seated, and identity (Type, VIP, WantDrink) is a pure function of
// (tavern, index), so a seq denotes the same customer at any height.
// VIPs want one specific drink (WantDrink), pay 3× its menu price, and
// wait half as long as their type's normal patience.
type Customer struct {
	Seq       uint64
	Type      int
	Arrival   int64
	Reserved  bool
	VIP       bool
	WantDrink int // meaningful only when VIP is true
}

// DuelState is the single active CHUG DUEL. The player commits a hash
// of (taps, secret) during the duel window; the rival's score derives
// from the entropy checkpoint recorded after that commit, so the tap
// count cannot be chosen against a known rival score. See RevealDuel.
type DuelState struct {
	RivalID      int
	OpenHeight   int64
	SeasonID     int64
	Nonce        uint64
	Commit       uint64 // CommitOf(secret) bound to the committed tap count
	HasCommit    bool
	CommitHeight int64
	TargetEpoch  int64 // entropy checkpoint epoch that scores the rival
}

// ServeRound is the single active BOUNCE round. The mug is consumed when the
// round opens; modifiers are snapshotted at open time.
type ServeRound struct {
	Nonce         uint64
	CustomerSeq   uint64
	Drink         int
	OpenHeight    int64
	Commit        uint64 // CommitOf(secret) from OpenServe
	Timing        int    // committed timing (valid when HasTiming)
	HasTiming     bool
	SubmitHeight  int64
	TargetEpoch   int64 // entropy checkpoint epoch that scores the round
	RepBonus      int64
	Matched       bool
	FestivalDrink int
	SeasonID      int64
	VIP           bool  // customer is a VIP (3× price; Perfect adds +2 combo)
	Golden        bool  // round opened during Golden Hour (tips ×2)
	Special       bool  // drink is Today's Special (+50% of menu price)
	ComboAtOpen   int   // combo snapshot at open (after idle reset); drives both bands and tip multiplier
	TierPct       int64 // customer-tier price multiplier (×100) at open
}

// DailyState holds one game day's quests and counters.
type DailyState struct {
	Day            int64
	Init           bool
	BreweryAtStart int
	QuestIdx       [3]int
	Claimed        [3]bool
	CompletionDone bool
	Sales          int
	Matched        int
	CollectBatches int
	CollectHighest int
	GoodPlus       int
	GreatPlus      int
	Perfect        int
	ScoreSales     int
	RescueClaimed  bool
}

// Tavern is one player's persistent state.
type Tavern struct {
	Owner address

	// Display profile chosen at Register: the keeper's name (shown on
	// the leaderboard instead of the raw address) and gender
	// (0 unspecified, 1 female, 2 male). Display only; no game rule
	// reads either field.
	Name   string
	Gender int

	Coins    int64
	Lifetime int64 // lifetime service coins (sales + tips + bonuses)

	Barley  int
	Hops    int
	Honey   int
	Berries int

	Ale   int
	Mead  int
	Berry int
	Jobs  []BrewJob

	TablesLevel     int
	BreweryLevel    int
	ReputationLevel int

	Customers      []Customer
	CustomerSeq    uint64 // last issued arrival index (every arrival step consumes one)
	NextArrival    int64
	ServeNonce     uint64
	Round          *ServeRound
	LastOpenHeight int64
	HasOpened      bool

	Combo             int
	BestCombo         int // highest combo streak ever reached
	MilestoneMask     int // combo milestones already paid this streak (bits 0,1,2)
	LastSuccessHeight int64
	HasSuccess        bool
	LastServe         string

	LifetimeSales int64

	// Seasonal state (reset when SeasonID rolls over).
	SeasonID       int64
	Score          int64
	ScoreMatched   int
	ScoreHeight    int64
	SeasonSales    int
	SeasonFeatured int
	SeasonMatched  int
	MilestoneDone  [3]bool

	Daily DailyState

	// Tutorial flags: bit0 first sale, bit1 first collect, bit2 first upgrade.
	TutorialFlags int
	TutorialDone  bool
	CosmeticFlags int

	// CHUG DUEL state.
	Duel               *DuelState
	DuelCount          uint64
	HighestRivalBeaten int // -1 until the first rival falls
	DuelWins           int
	DuelLosses         int
	LastDuelHeight     int64
	HasDueled          bool

	// Side-game state (Gnome Dice, High-Low Cards).
	Dice         *DiceState
	DiceCount    uint64
	DiceWins     int
	DiceLosses   int
	DiceTies     int
	HighLow      *HighLowState
	HighLowCount uint64
	LastGame     string

	// Party-game state (AI 포차: 31 Game, Up-Down, 369,
	// 아파트, 훈민정음, 딸기게임).
	PartyCount      uint64
	BR31            *BR31State
	UpDown          *UpDownState
	G369            *G369State
	Apartment       *ApartmentState
	Hunmin          *HunminState
	BerryGame       *BerryState
	Drunk           int   // 취기 0..5
	RestUntil       int64 // party games locked until this height at Drunk 5
	LastPartyRival  int   // -1 until the first party match vs a rival
	PartyLossStreak int   // consecutive losses vs LastPartyRival
	PartyWins       int
	PartyLosses     int
	LastParty       string

	// Attendance gacha: consecutive-day streak, tickets earned from it
	// (7-day streak +1 ticket, 30-day streak +5), and the active draw.
	AttendStreak  int
	LastAttendDay int64
	AttendInit    bool
	GachaTickets  int
	Gacha         *GachaState
	GachaCount    uint64

	// Chain store management (체인점).
	Stores            int   // 1 (the starting stall) .. 30
	LastChainClaimDay int64 // game day of the last chain-income settlement
	ChainEarned       int64 // lifetime chain income collected
}

// BR31State is one 31 Game match. Count is the last number
// said; whoever says 31 loses. AIDrunk (AI 취기) rises when the player
// takes a key number and makes the AI sloppier within this match.
type BR31State struct {
	RivalID     int
	Bet         int64
	Count       int
	Nonce       uint64
	SeasonID    int64
	AIDrunk     int
	Commit      uint64
	TargetEpoch int64
}

// UpDownState is one Up-Down game. The target derives from the
// player's revealed secret plus the entropy checkpoint recorded after
// the game opened, so it is not computable at open time. The target
// is recomputed from the secret on every guess and never stored or
// rendered. See StartUpDown.
type UpDownState struct {
	Bet         int64
	Commit      uint64
	Guesses     int
	OpenHeight  int64
	Nonce       uint64
	TargetEpoch int64
}

// G369State is one 369 match. Number is the next number the player must
// handle; the AI handles Number+1 after each correct player turn.
type G369State struct {
	RivalID     int
	Bet         int64
	Number      int
	Nonce       uint64
	SeasonID    int64
	Commit      uint64
	TargetEpoch int64
}

// ApartmentState is one 아파트 (hand-stack) game. The 8-hand stack
// (player ×2, three AI rivals ×2) and the target floor (5..28) derive
// from the commit-reveal seed fixed after open; whoever's hand lands
// on the target floor loses. Rivals holds the three AI seat rival ids.
type ApartmentState struct {
	Bet         int64
	OpenHeight  int64
	Nonce       uint64
	SeasonID    int64
	Rivals      [3]int
	Commit      uint64
	TargetEpoch int64
}

// HunminState is one 훈민정음 (initial-pair word) match. Players
// alternate naming unused two-syllable words matching the pair's
// initials; Used holds every accepted word (player and AI). The
// player must answer by Deadline or lose on timeout.
type HunminState struct {
	RivalID     int
	Bet         int64
	Pair        int
	Nonce       uint64
	SeasonID    int64
	Used        []string
	Deadline    int64
	Commit      uint64
	TargetEpoch int64
}

// BerryState is one 딸기게임 (strawberry) match. Each round shows a
// target count (1..5); the player must tap exactly that many times.
// The AI must also survive each round (mistake roll); surviving
// berryRounds rounds — or an AI fumble — wins.
type BerryState struct {
	RivalID     int
	Bet         int64
	Target      int
	Round       int
	Nonce       uint64
	SeasonID    int64
	OpenHeight  int64
	Commit      uint64
	TargetEpoch int64
	Seed        uint64 // set at RevealBerry; derives targets and AI rolls
	Revealed    bool
}

// DiceState is one active Gnome Dice roll; the bet is consumed at open
// and the dice derive from the commit-reveal seed at settle.
type DiceState struct {
	Bet         int64
	OpenHeight  int64
	Nonce       uint64
	Commit      uint64
	TargetEpoch int64
}

// HighLowState is one active High-Low Cards game. Card is the current
// face-up card (1..13); Streak counts correct guesses so far. The whole
// shoe derives from Seed, fixed at RevealHighLow; Seed is never rendered.
type HighLowState struct {
	Bet         int64
	Card        int
	Streak      int
	OpenHeight  int64
	Nonce       uint64
	Commit      uint64
	TargetEpoch int64
	Seed        uint64
	Revealed    bool
}

// GachaState is one active attendance-gacha draw. The prize tier
// derives from the commit-reveal seed; tickets are earned from
// attendance streaks only and prizes are in-game growth rewards.
type GachaState struct {
	OpenHeight  int64
	Nonce       uint64
	SeasonID    int64
	Commit      uint64
	TargetEpoch int64
}

// LeaderEntry is one seasonal leaderboard row. Name is the keeper's
// chosen display name snapshot; rankings show it instead of the raw
// address (the address stays as the row identity and tiebreak key).
type LeaderEntry struct {
	Addr        string
	Name        string
	Score       int64
	Matched     int
	FinalHeight int64
	SeasonID    int64
}

var taverns avl.Tree

// Entropy accumulator and checkpoints (v2 randomness). entropyAcc is
// mixed on every mutating call; checkpoints snapshot it once per
// checkpointSpan blocks. A checkpoint for epoch e holds the accumulator
// value accumulated through the end of epoch e-1 (recorded pre-mix by
// the first mutating call of epoch e), so it cannot be influenced by
// the recording call itself.
var entropyAcc uint64 = 0x9e3779b97f4a7c15
var entropyCalls uint64
var checkpointEpoch int64
var checkpointInit bool

type checkpointRec struct {
	Epoch int64
	Acc   uint64
	Ok    bool
}

var checkpoints [64]checkpointRec

var leaders []LeaderEntry
var prevLeaders []LeaderEntry
var globalSeason int64
var seasonInit bool

func require(ok bool, message string) {
	if !ok {
		panic(message)
	}
}

func number(n int) string { return strconv.Itoa(n) }
func amount(n int64) string {
	return strconv.FormatInt(n, 10)
}

func lookup(key string) *Tavern {
	v := taverns.Get(key)
	if v == nil {
		return nil
	}
	return v.(*Tavern)
}

// callerOf identifies the player from the realm call context. The call
// must arrive directly at this realm (cur.IsCurrent) from a user realm
// (cur.Previous().IsUser — a MsgCall or MsgRun signed by the user),
// and the player is that previous realm's address. Realm-to-realm
// calls are rejected, so a third-party realm cannot act on a user's
// tavern inside a transaction the user signed for another purpose
// (confused deputy). A future GNOT payment entry point (BuyItem) must
// additionally require cur.Previous().IsUserCall() so scripted MsgRun
// contexts cannot move funds. Every mutating entry point reaches
// callerOf exactly once (via owned or Register), which also mixes the
// entropy accumulator.
func callerOf(cur realm) address {
	require(cur.IsCurrent(), "Direct call to this realm required.")
	prev := cur.Previous()
	require(prev.IsUser(), "User call required; realm-to-realm calls are not accepted.")
	caller := prev.Address()
	mixEntropy(caller, runtime.ChainHeight())
	return caller
}

// ---- Entropy checkpoints and commit-reveal (v2 randomness) ----
//
// mixEntropy folds one mutating call into the accumulator. The first
// mutating call of a new epoch first records that epoch's checkpoint
// as the accumulator value accumulated through the previous epoch
// (pre-mix), so the recording call cannot influence the value it
// records. Games settle from the checkpoint of the epoch after the
// one in which they were opened: entropy that did not exist when the
// bet and secret-commit were made.
func mixEntropy(caller address, height int64) {
	epoch := height / checkpointSpan
	if !checkpointInit || epoch > checkpointEpoch {
		checkpoints[epoch%64] = checkpointRec{Epoch: epoch, Acc: entropyAcc, Ok: true}
		checkpointEpoch = epoch
		checkpointInit = true
	}
	entropyCalls++
	entropyAcc = mixHash(hash64("GTK/ENTROPY/V2",
		strconv.FormatUint(entropyAcc, 10), caller.String(), amount(height),
		strconv.FormatUint(entropyCalls, 10)))
}

// checkpointAcc returns the recorded checkpoint accumulator for an
// epoch, or false if that epoch's checkpoint has not been recorded yet
// (no mutating call has landed in that epoch) or has rotated out of
// the 64-epoch ring (reveal windows are far shorter than the ring).
func checkpointAcc(epoch int64) (uint64, bool) {
	rec := checkpoints[epoch%64]
	if !rec.Ok || rec.Epoch != epoch {
		return 0, false
	}
	return rec.Acc, true
}

// targetEpochFor returns the checkpoint epoch a game opened at height
// settles from: the next epoch after the opening epoch.
func targetEpochFor(height int64) int64 {
	return height/checkpointSpan + 1
}

// CommitOf is the commitment a client submits when opening a chance
// game: CommitOf(secret) for a random secret string it keeps until
// reveal. Exported so clients and tests compute it the same way.
func CommitOf(secret string) uint64 {
	return hash64("GTK/COMMIT/V2", secret)
}

// gameSeed derives a game's outcome seed from the revealed secret and
// the entropy checkpoint recorded after the game opened. It panics
// with a wait message while the checkpoint is not yet recorded.
func gameSeed(domain, secret string, targetEpoch int64, addr string, nonce uint64, extra ...string) uint64 {
	acc, ok := checkpointAcc(targetEpoch)
	require(ok, "Entropy checkpoint not recorded yet; wait a few blocks and retry.")
	parts := []string{domain, secret, strconv.FormatUint(acc, 10), addr, strconv.FormatUint(nonce, 10)}
	parts = append(parts, extra...)
	return mixHash(hash64(parts...))
}

// requireCommit checks a revealed secret against the stored commit.
func requireCommit(secret string, commit uint64) {
	require(len(secret) >= 4, "Secret must be at least 4 characters.")
	require(CommitOf(secret) == commit, "Secret does not match the commitment made at open.")
}

// requireRevealWindow enforces the settle deadline: after
// openHeight+revealWindowBlocks the game is forfeit. Returns true when
// the window has closed (caller settles as expired/forfeit).
func revealExpired(openHeight, height int64) bool {
	return height > openHeight+revealWindowBlocks
}

func owned(cur realm) (*Tavern, string) {
	caller := callerOf(cur)
	t := lookup(caller.String())
	require(t != nil, "Register a tavern first.")
	require(t.Owner == caller, "Caller does not own this tavern.")
	return t, caller.String()
}

func save(key string, t *Tavern) {
	require(t != nil && t.Owner.String() == key, "Invalid tavern ownership.")
	taverns.Set(key, t)
}

func spend(t *Tavern, cost int64) {
	require(cost > 0, "Cost must be positive.")
	require(t.Coins >= cost, "Not enough coins.")
	t.Coins -= cost
}

// credit adds coins. sale=true also counts toward lifetime service earnings.
func credit(t *Tavern, coins int64, sale bool) {
	require(coins > 0, "Reward must be positive.")
	require(t.Coins <= maxCoins-coins, "Coin cap reached; spend coins first.")
	if sale {
		require(t.Lifetime <= maxLifetime-coins, "Lifetime earnings cap reached.")
	}
	t.Coins += coins
	if sale {
		t.Lifetime += coins
	}
}

// hash64 is a small FNV-1a style hash over domain-separated parts.
func hash64(parts ...string) uint64 {
	h := uint64(1469598103934665603)
	for _, p := range parts {
		for i := 0; i < len(p); i++ {
			h ^= uint64(p[i])
			h *= 1099511628211
		}
		h ^= 0xff
		h *= 1099511628211
	}
	return h
}

// mixHash is a splitmix64-style avalanche finalizer. FNV-1a outputs for
// inputs differing only in a late part (reel index, die index) stay
// correlated in low bits, which skewed dice/slot derivations; side-game
// draws run through mixHash so each draw is well distributed.
func mixHash(h uint64) uint64 {
	h ^= h >> 33
	h *= 0xff51afd7ed558ccd
	h ^= h >> 33
	h *= 0xc4ceb9fe1a85ec53
	h ^= h >> 33
	return h
}

func dayID(height int64) int64    { return height / blocksPerDay }
func seasonID(height int64) int64 { return height / blocksPerSeason }

// festivalFor returns the featured drink and coin bonus for a season.
func festivalFor(season int64) (int, int64, string) {
	switch season % 3 {
	case 0:
		return drinkMead, 2, "Honey Moon Festival"
	case 1:
		return drinkBerry, 2, "Berry Bard Jubilee"
	default:
		return drinkAle, 1, "Foam & Stone Fair"
	}
}

func tableCapacity(level int) int {
	return 2 + 2*level // 4,6,8,10,12
}

func arrivalInterval(level int) int64 {
	return int64(13 - level) // 12,11,10,9,8
}

func breweryTimePercent(level int) int64 {
	switch level {
	case 1:
		return 100
	case 2:
		return 95
	case 3:
		return 90
	case 4:
		return 80
	default:
		return 70
	}
}

func reputationBonus(level int) int64 { return int64(level - 1) } // 0..4

func ingredientPrice(name string) int64 {
	switch name {
	case "barley":
		return 2
	case "hops":
		return 2
	case "honey":
		return 4
	case "berries":
		return 3
	}
	panic("Unknown ingredient: use barley, hops, honey, or berries.")
}

func drinkID(name string) int {
	switch name {
	case "ale":
		return drinkAle
	case "mead":
		return drinkMead
	case "berry":
		return drinkBerry
	}
	panic("Unknown drink: use ale, mead, or berry.")
}

func drinkName(id int) string {
	switch id {
	case drinkAle:
		return "ale"
	case drinkMead:
		return "mead"
	default:
		return "berry"
	}
}

func drinkPrice(id int) int64 {
	switch id {
	case drinkAle:
		return 6
	case drinkMead:
		return 12
	default:
		return 18
	}
}

func drinkUnlock(id int) int {
	switch id {
	case drinkAle:
		return 1
	case drinkMead:
		return 2
	default:
		return 3
	}
}

// recipe returns per-batch ingredients (barley, hops, honey, berries) and
// the base brew duration in blocks.
func recipe(id int) (int, int, int, int, int64) {
	switch id {
	case drinkAle:
		return 2, 2, 0, 0, 30
	case drinkMead:
		return 1, 0, 3, 0, 90
	default:
		return 0, 0, 2, 4, 180
	}
}

func drinkStock(t *Tavern, id int) int {
	switch id {
	case drinkAle:
		return t.Ale
	case drinkMead:
		return t.Mead
	default:
		return t.Berry
	}
}

func addDrink(t *Tavern, id int, n int) {
	switch id {
	case drinkAle:
		t.Ale += n
	case drinkMead:
		t.Mead += n
	default:
		t.Berry += n
	}
}

func customerPatience(ctype int) int64 {
	switch ctype {
	case custMiner:
		return 60
	case custBeekeeper:
		return 90
	default:
		return 75
	}
}

func customerPreferred(ctype int) int {
	switch ctype {
	case custMiner:
		return drinkAle
	case custBeekeeper:
		return drinkMead
	case custBard:
		return drinkBerry
	default:
		return -1 // traveler: any
	}
}

func preferenceBonus(ctype int) int64 {
	switch ctype {
	case custMiner:
		return 1
	case custBeekeeper:
		return 2
	case custBard:
		return 3
	default:
		return 1
	}
}

// rollCustomerType derives a customer's type from the arrival index
// alone. Identity is a pure function of (tavern, arrival index): the same
// index always yields the same customer, at any height and regardless of
// slot occupancy, so a seq read from Render denotes the same customer
// when the serve transaction lands a few blocks later.
func rollCustomerType(addr string, index uint64) int {
	r := hash64("GTK/CUSTOMER/V1", addr, strconv.FormatUint(index, 10)) % 100
	switch {
	case r < 40:
		return custMiner
	case r < 65:
		return custBeekeeper
	case r < 85:
		return custBard
	default:
		return custTraveler
	}
}

// rollVIP decides deterministically whether an arrival index is a VIP
// and, if so, which drink they want (ale 50%, mead 30%, berry wine 20%).
func rollVIP(addr string, index uint64) (bool, int) {
	return rollVIPChance(addr, index, vipChancePct)
}

// rollVIPChance is rollVIP with a caller-supplied VIP percentage
// (customer tiers raise it: 연예인 15%, 재벌 20%). The roll itself hashes
// only the arrival index; the percentage is the tier in effect when the
// arrival is materialized. Syncs run before any tier change (OpenStore
// syncs first), so a seated customer's VIP identity never flips later.
func rollVIPChance(addr string, index uint64, pct int) (bool, int) {
	r := hash64("GTK/VIP/V1", addr, strconv.FormatUint(index, 10)) % 100
	if r >= uint64(pct) {
		return false, -1
	}
	w := hash64("GTK/VIPDRINK/V1", addr, strconv.FormatUint(index, 10)) % 100
	switch {
	case w < 50:
		return true, drinkAle
	case w < 80:
		return true, drinkMead
	default:
		return true, drinkBerry
	}
}

// patienceOf is a customer's base patience: VIPs wait half as long
// (minimum 30 blocks).
func patienceOf(c Customer) int64 {
	return patienceAt(c, 1)
}

// patienceAt is a customer's effective patience at a chain-store count:
// the customer tier scales patience (직장인 ×0.9, 재벌 ×0.8) before the
// VIP halving (minimum 30). Patience is evaluated against the tavern's
// current store count, so opening stores can shorten the wait of
// customers already seated — richer crowds are less patient.
func patienceAt(c Customer, stores int) int64 {
	_, _, pct, _ := customerTier(stores)
	p := customerPatience(c.Type) * pct / 100
	if c.VIP {
		p /= 2
		if p < 30 {
			p = 30
		}
	}
	return p
}

// customerTierName is the display name of the crowd tier.
func customerTierName(stores int) string {
	name, _, _, _ := customerTier(stores)
	return name
}

// storeTierName names the venue tier for a chain-store count.
func storeTierName(stores int) string {
	switch {
	case stores >= 30:
		return "프랜차이즈 본사 Franchise HQ"
	case stores >= 20:
		return "루프탑 바 Rooftop Bar"
	case stores >= 10:
		return "감성 주점 Mood Tavern"
	case stores >= 5:
		return "이자카야 Izakaya"
	case stores >= 3:
		return "동네 술집 Neighborhood Pub"
	default:
		return "포장마차 Street Stall"
	}
}

// customerTier returns the crowd tier for a store count: display name,
// serve price multiplier (×100), patience multiplier (×100), and VIP
// arrival percentage. Richer crowds pay more, wait less, and bring
// more VIPs.
func customerTier(stores int) (string, int64, int64, int) {
	switch {
	case stores >= 11:
		return "재벌 Chaebol", 400, 80, 20
	case stores >= 6:
		return "연예인 Celebrity", 250, 100, 15
	case stores >= 3:
		return "직장인 Worker", 150, 90, 10
	default:
		return "학생 Student", 100, 100, vipChancePct
	}
}

// goldenAt reports whether a height falls in a Golden Hour window:
// height%1800 in [900, 1080) — 180 blocks of doubled tips every 1,800.
func goldenAt(height int64) bool {
	ph := height % goldenPeriod
	return ph >= goldenStart && ph < goldenStart+goldenLength
}

// goldenStatus returns (active, blocks remaining in window or until next).
func goldenStatus(height int64) (bool, int64) {
	ph := height % goldenPeriod
	if ph >= goldenStart && ph < goldenStart+goldenLength {
		return true, goldenStart + goldenLength - ph
	}
	until := goldenStart - ph
	if until < 0 {
		until += goldenPeriod
	}
	return false, until
}

// specialDrinkForDay rotates Today's Special by game day: ale, mead,
// berry wine, ale, ...
func specialDrinkForDay(day int64) int {
	return int(day % 3)
}

// specialBonus is +50% of the menu price (integer division; prices are
// even, so ale +3, mead +6, berry +9).
func specialBonus(id int) int64 {
	return drinkPrice(id) / 2
}

// specialBonusAt is Today's Special under a customer-tier price
// multiplier (×100): 50% of the tier-scaled price, rounded down. At
// tierPct 100 it equals specialBonus.
func specialBonusAt(id int, tierPct int64) int64 {
	return drinkPrice(id) * tierPct / 200
}

// bandThresholds returns the BOUNCE distance bands (perfect, great, good,
// scrape) for a round opened at the given combo. Past combo 10 the zone
// narrows in steps of 5 combo: shrink s = min((combo-10)/5, 3), giving
// perfect=max(1,3-s), great=max(perfect+2,8-2s), good=max(great+3,15-3s),
// scrape=max(good+4,25-4s). Perfect is always achievable (distance ≤1
// at worst), and combos ≤10 keep the original 3/8/15/25 bands.
func bandThresholds(comboAtOpen int) (int, int, int, int) {
	s := 0
	if comboAtOpen > 10 {
		s = (comboAtOpen - 10) / 5
		if s > 3 {
			s = 3
		}
	}
	perfect := 3 - s
	if perfect < 1 {
		perfect = 1
	}
	great := 8 - 2*s
	if great < perfect+2 {
		great = perfect + 2
	}
	good := 15 - 3*s
	if good < great+3 {
		good = great + 3
	}
	scrape := 25 - 4*s
	if scrape < good+4 {
		scrape = good + 4
	}
	return perfect, great, good, scrape
}

// applyComboIdleReset resets the combo streak when the last successful
// serve is more than comboIdleReset blocks in the past. It runs at
// round open, so the ComboAtOpen snapshot already reflects the reset:
// the judgement bands and the tip multiplier both derive from that one
// snapshot and can never reference different combo values.
func applyComboIdleReset(t *Tavern, height int64) {
	if t.HasSuccess && height-t.LastSuccessHeight > comboIdleReset {
		t.Combo = 0
		t.MilestoneMask = 0
	}
}

// effectiveCombo is the combo a round opened at `height` would snapshot:
// the stored combo after the idle reset. Render uses it (when no round
// is active) so the displayed streak and bands never promise a combo
// the next open would reset.
func effectiveCombo(t *Tavern, height int64) int {
	if t.HasSuccess && height-t.LastSuccessHeight > comboIdleReset {
		return 0
	}
	return t.Combo
}

// comboMilestone returns the (combo threshold, bonus coins) pairs paid
// once per streak.
func comboMilestone(i int) (int, int64) {
	switch i {
	case 0:
		return 5, 15
	case 1:
		return 10, 40
	default:
		return 20, 100
	}
}

// syncSeason resets per-season state when the season rolls over, and rolls
// the global leaderboard snapshot.
func syncSeason(t *Tavern, height int64) {
	s := seasonID(height)
	if !seasonInit {
		globalSeason = s
		seasonInit = true
	} else if s != globalSeason {
		prevLeaders = leaders
		leaders = nil
		globalSeason = s
	}
	if t.SeasonID != s {
		t.SeasonID = s
		t.Score = 0
		t.ScoreMatched = 0
		t.ScoreHeight = 0
		t.SeasonSales = 0
		t.SeasonFeatured = 0
		t.SeasonMatched = 0
		t.MilestoneDone = [3]bool{}
	}
}

// questTarget: [category][index] -> (target, reward).
func questTarget(cat, idx int) (int, int64) {
	switch cat {
	case 0: // hospitality
		switch idx {
		case 0:
			return 8, 20
		case 1:
			return 5, 25
		default:
			return 12, 30
		}
	case 1: // craft
		switch idx {
		case 0:
			return 3, 20
		case 1:
			return 2, 25
		default:
			return 5, 30
		}
	default: // bounce
		switch idx {
		case 0:
			return 5, 20
		case 1:
			return 3, 25
		default:
			return 2, 30
		}
	}
}

func questProgress(t *Tavern, cat int) int {
	d := &t.Daily
	switch cat {
	case 0:
		if d.QuestIdx[0] == 1 {
			return d.Matched
		}
		return d.Sales
	case 1:
		if d.QuestIdx[1] == 1 {
			return d.CollectHighest
		}
		return d.CollectBatches
	default:
		switch d.QuestIdx[2] {
		case 0:
			return d.GoodPlus
		case 1:
			return d.GreatPlus
		default:
			return d.Perfect
		}
	}
}

// syncDay (re)assigns daily quests on the first interaction of a day.
func syncDay(t *Tavern, height int64) {
	day := dayID(height)
	if t.Daily.Init && t.Daily.Day == day {
		return
	}
	// Attendance streak for gacha tickets: a mutating call on a new
	// game day extends the streak; 7-day streaks earn 1 ticket and
	// 30-day streaks earn 5. Tickets are never purchasable.
	if t.AttendInit && day == t.LastAttendDay+1 {
		t.AttendStreak++
	} else {
		t.AttendStreak = 1
	}
	t.AttendInit = true
	t.LastAttendDay = day
	if t.AttendStreak%7 == 0 {
		t.GachaTickets++
	}
	if t.AttendStreak%30 == 0 {
		t.GachaTickets += 5
	}
	addr := t.Owner.String()
	d := DailyState{Day: day, Init: true, BreweryAtStart: t.BreweryLevel}
	for cat := 0; cat < 3; cat++ {
		d.QuestIdx[cat] = int(hash64("GTK/QUEST/V1", addr, amount(day), number(cat)) % 3)
	}
	t.Daily = d
}

// arrivalCustomer builds the customer for arrival step `index` arriving
// at height `arrival`. Seq is the arrival index itself and identity
// (type, VIP roll, wanted drink) hashes only (tavern, index), so an
// arrival's seq, type, preference, and arrival block are fixed the
// moment its step is reached and never drift as height advances.
func arrivalCustomer(t *Tavern, index uint64, arrival int64, vipPct int) Customer {
	addr := t.Owner.String()
	vip, want := rollVIPChance(addr, index, vipPct)
	return Customer{
		Seq:       index,
		Type:      rollCustomerType(addr, index),
		Arrival:   arrival,
		VIP:       vip,
		WantDrink: want,
	}
}

// simulateCustomers computes the seated customers at `height` from the
// stored state without mutating it, returning the seated list plus the
// advanced arrival counters (next arrival height, last issued index).
// syncCustomers and Render's projection share this one simulation, so
// they always agree.
//
// Every arrival step consumes its index whether or not the customer is
// seated, so seq assignment never depends on slot occupancy. An arrival
// is seated when it is still within its patience at `height` and a table
// slot remains after earlier arrivals; arrivals whose patience already
// ran out consume their index but hold no slot, leaving it free for
// later arrivals (no phantom customers, no negative timers). Because
// the unexpired pool only shrinks as height grows, a customer seated at
// one height stays seated at every later height until they depart — a
// seq seen on a stale Render still denotes the same seated customer, or
// has cleanly departed.
func simulateCustomers(t *Tavern, height int64) ([]Customer, int64, uint64) {
	seated := make([]Customer, 0, len(t.Customers))
	roundActive := t.Round != nil && height < t.Round.OpenHeight+serveWindowBlocks+1
	for _, c := range t.Customers {
		if c.Reserved {
			if roundActive {
				seated = append(seated, c)
			}
			continue
		}
		if height >= c.Arrival+patienceAt(c, t.Stores) {
			continue
		}
		seated = append(seated, c)
	}

	interval := arrivalInterval(t.TablesLevel)
	next := t.NextArrival
	count := t.CustomerSeq
	if next <= height-offlineLookback {
		missed := (height-offlineLookback-next)/interval + 1
		next += missed * interval
		count += uint64(missed)
	}
	_, _, _, vipPct := customerTier(t.Stores)
	capacity := tableCapacity(t.TablesLevel)
	for next <= height {
		count++
		cust := arrivalCustomer(t, count, next, vipPct)
		if height < cust.Arrival+patienceAt(cust, t.Stores) && len(seated) < capacity {
			seated = append(seated, cust)
		}
		next += interval
	}
	return seated, next, count
}

// syncCustomers expires an overdue serve round, then materializes the
// shared customer simulation into stored state.
func syncCustomers(t *Tavern, height int64) {
	if t.Round != nil && height >= t.Round.OpenHeight+serveWindowBlocks+1 {
		expireRound(t)
	}
	seated, next, count := simulateCustomers(t, height)
	t.Customers = seated
	t.NextArrival = next
	t.CustomerSeq = count
}

func syncAll(t *Tavern, height int64) {
	syncSeason(t, height)
	syncDay(t, height)
	syncCustomers(t, height)
}

func removeCustomer(t *Tavern, seq uint64) {
	for i, c := range t.Customers {
		if c.Seq == seq {
			t.Customers = append(t.Customers[:i], t.Customers[i+1:]...)
			return
		}
	}
}

// expireRound settles an overdue round: the mug stays consumed, the customer
// leaves, and the combo resets.
func expireRound(t *Tavern) {
	if t.Round == nil {
		return
	}
	removeCustomer(t, t.Round.CustomerSeq)
	t.Round = nil
	t.Combo = 0
	t.MilestoneMask = 0
	t.LastServe = "expired: the mug went flat and the customer left."
}

func tutorialGrant(t *Tavern, bit int, coins int64) {
	if t.TutorialFlags&bit != 0 {
		return
	}
	t.TutorialFlags |= bit
	credit(t, coins, false)
	if t.TutorialFlags == 7 && !t.TutorialDone {
		t.TutorialDone = true
		credit(t, 20, false)
	}
}

// updateLeaderboard reinserts the player's seasonal entry. Scores never
// decrease within a season, so reconsidering current leaders plus this
// player is sufficient.
func updateLeaderboard(t *Tavern) {
	key := t.Owner.String()
	candidates := make([]LeaderEntry, 0, len(leaders)+1)
	for _, e := range leaders {
		if e.Addr != key && e.SeasonID == t.SeasonID {
			candidates = append(candidates, e)
		}
	}
	candidates = append(candidates, LeaderEntry{
		Addr: key, Name: t.Name, Score: t.Score, Matched: t.ScoreMatched,
		FinalHeight: t.ScoreHeight, SeasonID: t.SeasonID,
	})
	for i := 1; i < len(candidates); i++ {
		for j := i; j > 0; j-- {
			if !leaderBetter(candidates[j], candidates[j-1]) {
				break
			}
			candidates[j], candidates[j-1] = candidates[j-1], candidates[j]
		}
	}
	if len(candidates) > leaderboardSize {
		candidates = candidates[:leaderboardSize]
	}
	leaders = candidates
}

func leaderBetter(a, b LeaderEntry) bool {
	if a.Score != b.Score {
		return a.Score > b.Score
	}
	if a.Matched != b.Matched {
		return a.Matched > b.Matched
	}
	if a.FinalHeight != b.FinalHeight {
		return a.FinalHeight < b.FinalHeight
	}
	return a.Addr < b.Addr
}

// cleanTavernName validates a keeper display name: 1..32 runes after
// trimming, no control characters. The name is user-controlled text
// reflected into Render output, so every render path escapes it with
// escapeMarkdown; validation here only bounds length and layout abuse.
func cleanTavernName(name string) string {
	name = strings.TrimSpace(name)
	require(name != "", "Tavern name must not be empty.")
	require(len([]rune(name)) <= 32, "Tavern name must be at most 32 characters.")
	for _, r := range name {
		require(r >= 0x20 && r != 0x7f, "Tavern name must not contain control characters.")
	}
	return name
}

// Register opens a tavern for the caller. name is the keeper's chosen
// display name (shown on the leaderboard instead of the raw address);
// gender is 0 unspecified, 1 female, 2 male. Both are display profile
// only and never affect game rules.
func Register(cur realm, name string, gender int) {
	caller := callerOf(cur)
	key := caller.String()
	require(lookup(key) == nil, "This address already has a tavern.")
	require(gender >= 0 && gender <= 2, "Gender must be 0 (unspecified), 1 (female), or 2 (male).")

	height := runtime.ChainHeight()
	t := &Tavern{
		Owner:              caller,
		Name:               cleanTavernName(name),
		Gender:             gender,
		Coins:              startingCoins,
		Barley:             12,
		Hops:               12,
		Honey:              4,
		Berries:            4,
		Ale:                6,
		TablesLevel:        1,
		BreweryLevel:       1,
		ReputationLevel:    1,
		SeasonID:           seasonID(height),
		NextArrival:        height + arrivalInterval(1),
		LastServe:          "No customers served yet.",
		HighestRivalBeaten: -1,
		LastGame:           "No side games played yet.",
		LastPartyRival:     -1,
		LastParty:          "No party games played yet.",
		Stores:             1,
		LastChainClaimDay:  dayID(height),
	}
	for i := 0; i < 2; i++ {
		t.CustomerSeq++
		t.Customers = append(t.Customers, Customer{
			Seq: t.CustomerSeq, Type: custMiner, Arrival: height,
		})
	}
	syncSeason(t, height)
	syncDay(t, height)
	save(key, t)
	updateLeaderboard(t)
}

// SetTavernName renames the caller's tavern. The leaderboard snapshot
// refreshes immediately so rankings show the new name.
func SetTavernName(cur realm, name string) {
	t, key := owned(cur)
	t.Name = cleanTavernName(name)
	save(key, t)
	updateLeaderboard(t)
}

func BuyIngredients(cur realm, ingredient string, quantity int) {
	t, key := owned(cur)
	require(quantity > 0 && quantity <= maxPurchase, "Quantity must be 1..1000.")
	price := ingredientPrice(ingredient)

	var stock *int
	switch ingredient {
	case "barley":
		stock = &t.Barley
	case "hops":
		stock = &t.Hops
	case "honey":
		stock = &t.Honey
	default:
		stock = &t.Berries
	}
	require(*stock <= maxIngredients-quantity, "Ingredient storage is full.")

	syncAll(t, runtime.ChainHeight())
	spend(t, price*int64(quantity))
	*stock += quantity
	save(key, t)
}

func StartBrew(cur realm, name string) {
	t, key := owned(cur)
	id := drinkID(name)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(t.BreweryLevel >= drinkUnlock(id), "Brewery level too low for this recipe.")
	require(len(t.Jobs) < t.BreweryLevel, "All brewing slots are busy; collect finished batches first.")

	barley, hops, honey, berries, base := recipe(id)
	require(t.Barley >= barley, "Not enough barley.")
	require(t.Hops >= hops, "Not enough hops.")
	require(t.Honey >= honey, "Not enough honey.")
	require(t.Berries >= berries, "Not enough berries.")

	pending := 0
	for _, j := range t.Jobs {
		if j.Drink == id {
			pending += mugsPerBatch
		}
	}
	require(drinkStock(t, id)+pending <= maxDrinksEach-mugsPerBatch,
		"Drink storage, including pending batches, would exceed its cap.")

	duration := (base*breweryTimePercent(t.BreweryLevel) + 99) / 100
	if duration < 1 {
		duration = 1
	}
	t.Barley -= barley
	t.Hops -= hops
	t.Honey -= honey
	t.Berries -= berries
	t.Jobs = append(t.Jobs, BrewJob{Drink: id, Ready: height + duration})
	save(key, t)
}

func CollectBrews(cur realm) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	found := false
	for _, j := range t.Jobs {
		if j.Ready <= height {
			found = true
		}
	}
	require(found, "No finished batches to collect.")

	highest := drinkAle
	if t.Daily.BreweryAtStart >= 3 {
		highest = drinkBerry
	} else if t.Daily.BreweryAtStart == 2 {
		highest = drinkMead
	}

	pending := make([]BrewJob, 0, len(t.Jobs))
	collected := 0
	for _, j := range t.Jobs {
		if j.Ready > height {
			pending = append(pending, j)
			continue
		}
		addDrink(t, j.Drink, mugsPerBatch)
		collected++
		t.Daily.CollectBatches++
		if j.Drink == highest {
			t.Daily.CollectHighest++
		}
	}
	t.Jobs = pending
	if collected > 0 {
		tutorialGrant(t, 2, 15)
	}
	save(key, t)
}

// baseCenter derives the public moving BOUNCE target for a round at a
// height. This is the target the client displays; the scored center
// adds a checkpoint jitter the player cannot know when committing
// timing (see scoredCenter).
func baseCenter(cur realm, t *Tavern, r *ServeRound, height int64) int {
	seed := hash64("GTK/BOUNCE/V2", runtime.ChainID(), cur.PkgPath(),
		t.Owner.String(), amount(r.OpenHeight), strconv.FormatUint(r.Nonce, 10))
	phase := int64(seed % 80)
	x := (phase + 3*(height-r.OpenHeight)) % 80
	center := int64(10) + x
	if x > 40 {
		center = 10 + (80 - x)
	}
	if (seed>>8)&1 == 1 {
		center = 100 - center
	}
	return int(center)
}

// OpenServe opens a BOUNCE round. commit is CommitOf(secret) for a
// client-generated secret revealed at SettleServe.
func OpenServe(cur realm, customerSeq int, drink string, commit uint64) uint64 {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(t.Round == nil, "A serve round is already active.")
	require(blocksPerSeason-height%blocksPerSeason > serveWindowBlocks,
		"Festival closing — last call complete; rounds reopen next season.")
	if t.HasOpened {
		require(height-t.LastOpenHeight >= minOpenInterval, "Wait at least 2 blocks between serve rounds.")
	}
	id := drinkID(drink)
	require(t.BreweryLevel >= drinkUnlock(id), "Brewery level too low for this drink.")
	require(drinkStock(t, id) > 0, "No mugs of this drink available.")

	var cust *Customer
	for i := range t.Customers {
		if t.Customers[i].Seq == uint64(customerSeq) {
			cust = &t.Customers[i]
			break
		}
	}
	require(cust != nil, "Customer not found (they may have left).")
	require(!cust.Reserved, "Customer is already being served.")

	addDrink(t, id, -1) // the mug is consumed at open; no refund on expiry
	cust.Reserved = true
	applyComboIdleReset(t, height) // snapshot below already reflects any idle reset
	t.ServeNonce++
	_, tierPct, _, _ := customerTier(t.Stores)
	featured, _, _ := festivalFor(seasonID(height))
	matched := customerPreferred(cust.Type) == id || cust.Type == custTraveler
	if cust.VIP {
		matched = id == cust.WantDrink
	}
	t.Round = &ServeRound{
		Nonce:         t.ServeNonce,
		CustomerSeq:   cust.Seq,
		Drink:         id,
		OpenHeight:    height,
		Commit:        commit,
		RepBonus:      reputationBonus(t.ReputationLevel),
		Matched:       matched,
		FestivalDrink: featured,
		SeasonID:      seasonID(height),
		VIP:           cust.VIP,
		Golden:        goldenAt(height),
		Special:       id == specialDrinkForDay(dayID(height)),
		ComboAtOpen:   t.Combo,
		TierPct:       tierPct,
	}
	t.LastOpenHeight = height
	t.HasOpened = true
	save(key, t)
	return t.ServeNonce
}

// SubmitServeTiming commits the player's timing for the active round
// in blocks H+1..H+8. The scored center is fixed only later, from the
// entropy checkpoint of the epoch after submission, so the timing is
// chosen blind to the final center's jitter.
func SubmitServeTiming(cur realm, nonce uint64, timing int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Round != nil, "No active serve round.")
	r := t.Round
	require(r.Nonce == nonce, "Round nonce mismatch.")
	require(timing >= 0 && timing <= 100, "Timing must be 0..100.")
	require(height > r.OpenHeight, "Timing can be submitted from the next block.")
	require(!r.HasTiming, "Timing already submitted for this round.")

	if height >= r.OpenHeight+serveWindowBlocks+1 {
		expireRound(t)
		save(key, t)
		return "expired"
	}

	r.Timing = timing
	r.HasTiming = true
	r.SubmitHeight = height
	r.TargetEpoch = targetEpochFor(height)
	save(key, t)
	return "submitted"
}

// scoredCenter is the center a round is scored against: the public
// base center at the submit height plus a jitter in [-6, 6] from the
// commit-reveal seed (secret + post-submit entropy checkpoint). The
// jitter did not exist when timing was committed, so Perfect cannot
// be scripted; human timing against the displayed target still earns
// Great/Good reliably and Perfect when the jitter is small.
func scoredCenter(cur realm, t *Tavern, r *ServeRound, secret string) int {
	seed := gameSeed("GTK/BOUNCE/JITTER/V2", secret, r.TargetEpoch, t.Owner.String(), r.Nonce)
	jitter := int(seed%13) - 6
	center := baseCenter(cur, t, r, r.SubmitHeight) + jitter
	if center < 0 {
		center = 0
	}
	if center > 100 {
		center = 100
	}
	return center
}

// SettleServe scores the round once its entropy checkpoint exists.
// The secret must match the commit made at OpenServe. A round whose
// timing was never submitted, or settled after the reveal window,
// expires (mug lost, combo reset) exactly like a v1 expiry.
func SettleServe(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Round != nil, "No active serve round.")
	r := t.Round

	if !r.HasTiming {
		require(height >= r.OpenHeight+serveWindowBlocks+1,
			"Submit timing first (SubmitServeTiming), then settle.")
		expireRound(t)
		save(key, t)
		return "expired"
	}
	if revealExpired(r.OpenHeight, height) {
		expireRound(t)
		save(key, t)
		return "expired"
	}
	requireCommit(secret, r.Commit)

	var cust *Customer
	for i := range t.Customers {
		if t.Customers[i].Seq == r.CustomerSeq {
			cust = &t.Customers[i]
			break
		}
	}
	require(cust != nil, "Reserved customer missing.")

	center := scoredCenter(cur, t, r, secret)
	distance := r.Timing - center
	if distance < 0 {
		distance = -distance
	}

	// No idle reset here: it was applied at round open, so the snapshot
	// r.ComboAtOpen drives both the bands below and the tip multiplier.
	perfectMax, greatMax, goodMax, scrapeMax := bandThresholds(r.ComboAtOpen)
	grade := "spill"
	var baseTip int64
	sale := false
	switch {
	case distance <= perfectMax:
		grade, baseTip, sale = "perfect", 6, true
	case distance <= greatMax:
		grade, baseTip, sale = "great", 4, true
	case distance <= goodMax:
		grade, baseTip, sale = "good", 2, true
	case distance <= scrapeMax:
		grade, sale = "scrape", true
	}

	var payout int64
	var milestoneBonus int64
	if sale {
		if grade == "scrape" {
			t.Combo = 0
			t.MilestoneMask = 0
		} else {
			inc := 1
			if grade == "perfect" && r.VIP {
				inc = 2
			}
			// The new combo derives from the open-time snapshot, never
			// from live state a resolve-time reset could have changed.
			newCombo := r.ComboAtOpen + inc
			t.Combo = newCombo
			if newCombo > t.BestCombo {
				t.BestCombo = newCombo
			}
			t.LastSuccessHeight = height
			t.HasSuccess = true
			for i := 0; i < 3; i++ {
				threshold, bonus := comboMilestone(i)
				if r.ComboAtOpen < threshold && newCombo >= threshold && t.MilestoneMask&(1<<uint(i)) == 0 {
					t.MilestoneMask |= 1 << uint(i)
					milestoneBonus += bonus
				}
			}
		}
		// Tip multiplier tiers key off the combo this serve produces
		// (snapshot + increment, now stored in t.Combo) — the same
		// snapshot the bands above used.
		mult := int64(100)
		switch {
		case t.Combo >= 10:
			mult = 200
		case t.Combo >= 6:
			mult = 150
		case t.Combo >= 3:
			mult = 125
		}
		tip := baseTip * mult / 100
		if r.Golden {
			tip *= 2
		}
		// Customer-tier pricing: the tier multiplier applies to the
		// drink price (and to Today's Special, which is price-derived),
		// stacking multiplicatively with the VIP 3×. Tips keep only
		// the combo and Golden Hour multipliers; reputation, preference,
		// and festival bonuses stay flat. All divisions round down.
		price := drinkPrice(r.Drink) * r.TierPct / 100
		if r.VIP {
			price *= 3
		}
		payout = price + r.RepBonus + tip
		if r.Matched {
			payout += preferenceBonus(cust.Type)
		}
		if r.Drink == r.FestivalDrink {
			_, bonus, _ := festivalFor(r.SeasonID)
			payout += bonus
		}
		if r.Special {
			payout += specialBonusAt(r.Drink, r.TierPct)
		}
		credit(t, payout, true)
		if milestoneBonus > 0 {
			credit(t, milestoneBonus, true)
		}
		t.LifetimeSales++

		t.Daily.Sales++
		if r.Matched {
			t.Daily.Matched++
		}
		if grade != "scrape" {
			t.Daily.GoodPlus++
			if grade == "great" || grade == "perfect" {
				t.Daily.GreatPlus++
			}
			if grade == "perfect" {
				t.Daily.Perfect++
			}
		}

		if r.SeasonID == t.SeasonID {
			t.SeasonSales++
			if r.Matched {
				t.SeasonMatched++
			}
			if r.Drink == r.FestivalDrink {
				t.SeasonFeatured++
			}
			if t.Daily.ScoreSales < scoreSalesPerDay {
				t.Daily.ScoreSales++
				score := int64(5)
				if r.Matched {
					score += 2
					t.ScoreMatched++
				}
				if grade == "great" {
					score += 1
				}
				if grade == "perfect" {
					score += 2
				}
				t.Score += score
				t.ScoreHeight = height
			}
		}
		tutorialGrant(t, 1, 10)
	} else {
		t.Combo = 0
		t.MilestoneMask = 0
	}

	removeCustomer(t, r.CustomerSeq)
	t.Round = nil
	tags := ""
	if r.VIP {
		tags += " [VIP]"
	}
	if r.Golden {
		tags += " [Golden Hour]"
	}
	if r.Special {
		tags += " [Today's Special]"
	}
	if milestoneBonus > 0 {
		tags += " [combo milestone +" + amount(milestoneBonus) + "]"
	}
	t.LastServe = grade + ": " + drinkName(r.Drink) +
		", timing " + number(r.Timing) + ", target " + number(center) +
		", payout " + amount(payout+milestoneBonus) + " coins, combo " + number(t.Combo) + "." + tags
	save(key, t)
	if sale {
		updateLeaderboard(t)
	}
	return grade
}

func upgradeCost(kind string, t *Tavern) int64 {
	switch kind {
	case "tables":
		return [4]int64{90, 260, 650, 1500}[t.TablesLevel-1]
	case "brewery":
		return [4]int64{140, 420, 1100, 2600}[t.BreweryLevel-1]
	case "reputation":
		return [4]int64{120, 360, 950, 2200}[t.ReputationLevel-1]
	}
	panic("Unknown upgrade: use tables, brewery, or reputation.")
}

func reputationSalesRequired(level int) int64 {
	return [4]int64{15, 60, 180, 400}[level-2]
}

func Upgrade(cur realm, kind string) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	switch kind {
	case "tables":
		require(t.TablesLevel < maxTablesLevel, "Tables are already fully upgraded.")
	case "brewery":
		require(t.BreweryLevel < maxBreweryLevel, "Brewery is already fully upgraded.")
	case "reputation":
		require(t.ReputationLevel < maxReputationLevel, "Reputation is already fully upgraded.")
		require(t.LifetimeSales >= reputationSalesRequired(t.ReputationLevel+1),
			"More lifetime sales required for this reputation level.")
	default:
		panic("Unknown upgrade: use tables, brewery, or reputation.")
	}

	spend(t, upgradeCost(kind, t))
	switch kind {
	case "tables":
		t.TablesLevel++
		t.NextArrival = height + arrivalInterval(t.TablesLevel)
	case "brewery":
		t.BreweryLevel++
	case "reputation":
		t.ReputationLevel++
	}
	tutorialGrant(t, 4, 20)
	save(key, t)
}

func ClaimDailyQuest(cur realm, id int) {
	t, key := owned(cur)
	syncAll(t, runtime.ChainHeight())
	require(id >= 0 && id < 3, "Quest id must be 0, 1, or 2.")
	require(!t.Daily.Claimed[id], "Quest reward already claimed.")
	target, reward := questTarget(id, t.Daily.QuestIdx[id])
	require(questProgress(t, id) >= target, "Quest is not complete yet.")
	credit(t, reward, false)
	t.Daily.Claimed[id] = true
	save(key, t)
}

func ClaimDailyCompletion(cur realm) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	require(t.Daily.Claimed[0] && t.Daily.Claimed[1] && t.Daily.Claimed[2],
		"Claim all three daily quests first.")
	require(!t.Daily.CompletionDone, "Daily completion bonus already claimed.")
	credit(t, 25, false)
	t.Score += 40
	t.ScoreHeight = height
	t.Daily.CompletionDone = true
	save(key, t)
	updateLeaderboard(t)
}

func ClaimFestivalMilestone(cur realm, id int) {
	t, key := owned(cur)
	syncAll(t, runtime.ChainHeight())
	require(id >= 0 && id < 3, "Milestone id must be 0, 1, or 2.")
	require(!t.MilestoneDone[id], "Milestone already claimed this season.")
	switch id {
	case 0:
		require(t.SeasonSales >= 40, "Serve 40 customers this season.")
		credit(t, 80, false)
	case 1:
		require(t.SeasonFeatured >= 30, "Sell 30 featured drinks this season.")
		credit(t, 120, false)
	default:
		require(t.SeasonMatched >= 75, "Make 75 preference-matched sales this season.")
		credit(t, 100, false)
		t.CosmeticFlags |= 1 << uint(t.SeasonID%3)
	}
	t.MilestoneDone[id] = true
	save(key, t)
}

func canBrewAny(t *Tavern) bool {
	for id := drinkAle; id <= drinkBerry; id++ {
		if t.BreweryLevel < drinkUnlock(id) {
			continue
		}
		b, h, ho, be, _ := recipe(id)
		if t.Barley >= b && t.Hops >= h && t.Honey >= ho && t.Berries >= be {
			return true
		}
	}
	return false
}

func ClaimRescue(cur realm) {
	t, key := owned(cur)
	syncAll(t, runtime.ChainHeight())
	require(!t.Daily.RescueClaimed, "Rescue grant already claimed today.")
	require(t.Coins < rescueThreshold, "Rescue is only for taverns below 8 coins.")
	require(t.Ale+t.Mead+t.Berry == 0, "Rescue requires no finished drinks.")
	require(len(t.Jobs) == 0, "Rescue requires no brewing batches.")
	require(t.Round == nil, "Rescue requires no active serve round.")
	require(!canBrewAny(t), "Rescue requires ingredients insufficient for any unlocked recipe.")
	credit(t, rescueGrant, false)
	t.Daily.RescueClaimed = true
	save(key, t)
}

// ---- Chain stores (체인점 management) ----
//
// The management core: earn coins by selling drinks and winning games
// against customers, then open chain stores. Each store beyond the
// first pays passive income per game day, and the store count raises
// the customer tier (학생 → 직장인 → 연예인 → 재벌). Opening store n
// costs 200 × n^1.6 coins and requires a season score of at least
// 50 × n (the reputation gate). Rival shop owners — the CHUG DUEL
// ladder — hold districts: stores 5/10/20/30 additionally require
// beating duel rivals 1/2/3/4 (ids 0/1/2/3).

// storeCost is the coin cost of opening store n (2..30): 200 × n^1.6
// rounded to the nearest integer. The values are tabulated (the realm
// avoids floating-point exponentiation); each entry is the exact
// rounding of the formula: store 2 = 606, 3 = 1160, 5 = 2627,
// 10 = 7962, 20 = 24137, 30 = 46177.
func storeCost(n int) int64 {
	costs := [31]int64{
		0, 0, 606, 1160, 1838, 2627, 3516, 4500, 5572, 6727, 7962,
		9274, 10659, 12115, 13641, 15233, 16890, 18610, 20392, 22235,
		24137, 26096, 28113, 30185, 32312, 34493, 36727, 39013, 41351,
		43739, 46177,
	}
	return costs[n]
}

// storeScoreGate is the season-score reputation requirement for store n.
func storeScoreGate(n int) int64 {
	return 50 * int64(n)
}

// storeRivalGate returns the duel rival id that must be beaten before
// opening store n, or -1 when no district lock applies.
func storeRivalGate(n int) int {
	switch {
	case n >= 30:
		return 3
	case n >= 20:
		return 2
	case n >= 10:
		return 1
	case n >= 5:
		return 0
	default:
		return -1
	}
}

// storeDailyRate is one store's passive income per game day, by store
// index: stores 2–3 pay 8, 4–5 pay 14, 6–10 pay 22, 11–20 pay 35,
// 21–30 pay 55. Store 1 (your own stall) pays nothing — you work it.
func storeDailyRate(idx int) int64 {
	switch {
	case idx >= 21:
		return 55
	case idx >= 11:
		return 35
	case idx >= 6:
		return 22
	case idx >= 4:
		return 14
	case idx >= 2:
		return 8
	default:
		return 0
	}
}

// dailyChainRate is the whole chain's passive income per game day.
func dailyChainRate(stores int) int64 {
	var total int64
	for i := 2; i <= stores; i++ {
		total += storeDailyRate(i)
	}
	return total
}

// chainClaimDays is the number of whole game days of chain income
// waiting to be claimed, capped at chainClaimCapDays. Days beyond
// the cap are forfeited at settlement, so claim at least weekly.
func chainClaimDays(t *Tavern, height int64) int64 {
	days := dayID(height) - t.LastChainClaimDay
	if days < 0 {
		days = 0
	}
	if days > chainClaimCapDays {
		days = chainClaimCapDays
	}
	return days
}

// pendingChainIncome is the unclaimed chain income at a height:
// capped whole days × the current daily rate.
func pendingChainIncome(t *Tavern, height int64) int64 {
	return chainClaimDays(t, height) * dailyChainRate(t.Stores)
}

// settleChainIncome pays out pending chain income and restarts the
// accrual clock at the current day. It runs inside ClaimChainIncome
// and at the start of OpenStore (so a new store never retroactively
// earns for days before it opened). Returns the amount paid.
func settleChainIncome(t *Tavern, height int64) int64 {
	amount := pendingChainIncome(t, height)
	t.LastChainClaimDay = dayID(height)
	if amount > 0 {
		credit(t, amount, false)
		t.ChainEarned += amount
	}
	return amount
}

// OpenStore opens the next chain store. Pending chain income settles
// first (at the old store count), then the reputation gate (season
// score ≥ 50 × n), the rival district lock, and the coin cost apply.
func OpenStore(cur realm) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(t.Stores < maxStores, "Chain complete: all 30 stores are open.")
	n := t.Stores + 1
	if need := storeRivalGate(n); need >= 0 {
		name, _, _, _ := rivalInfo(need)
		require(t.HighestRivalBeaten >= need,
			"District locked: beat rival shop owner "+name+" in a CHUG DUEL before opening store "+number(n)+".")
	}
	require(t.Score >= storeScoreGate(n),
		"Reputation gate: season score "+amount(storeScoreGate(n))+" required to open store "+number(n)+
			" (you have "+amount(t.Score)+").")

	settleChainIncome(t, height)
	spend(t, storeCost(n))
	t.Stores = n
	save(key, t)
}

// ClaimChainIncome collects accrued passive income from chain stores:
// whole game days since the last settlement (capped at 7) times the
// chain's daily rate.
func ClaimChainIncome(cur realm) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(t.Stores >= 2, "Open a second store to earn chain income.")
	require(pendingChainIncome(t, height) > 0,
		"No chain income accrued yet — income lands per whole game day.")
	settleChainIncome(t, height)
	save(key, t)
}

// ---- CHUG DUEL ----
//
// A speed-drinking versus against rival gnomes. Honesty model, same as the
// BOUNCE serve: the chain cannot verify physical taps. What it does verify
// is that the submitted tap count is physically plausible for the elapsed
// window (at most duelTapsPerBlock taps per block), and it derives the
// rival's score from the commit-reveal seed (checkpoint entropy after
// the tap commit) so the tap count cannot be chosen against a known
// score. A script can still commit the cap, which wins about two
// times in three — never guaranteed. Do not attach real-money prizes
// to duel outcomes.

// rivalInfo returns (name, base pace in taps per 10 blocks, coin prize,
// season score prize) for a rival tier.
func rivalInfo(id int) (string, int, int64, int64) {
	switch id {
	case 0:
		return "Pip the Quick", 45, 30, 10
	case 1:
		return "Marta Foambeard", 60, 60, 20
	case 2:
		return "Old Bramble", 75, 120, 35
	default:
		return "Grimjaw the Bottomless", 90, 250, 60
	}
}

// duelTapCap is the maximum tap count a player may commit for a duel
// against rivalID over the given elapsed window: 115% of the rival's
// base pace. The rival's scored pace varies 85%..130% of base by seed
// (see rivalScore), so committing the cap wins about two times in
// three — never guaranteed. The cap also cannot exceed the physical
// ceiling of duelTapsPerBlock per elapsed block.
func duelTapCap(rivalID int, elapsed int64) int {
	_, base, _, _ := rivalInfo(rivalID)
	tapCap := base * int(elapsed) * 115 / 1000
	if phys := duelTapsPerBlock * int(elapsed); tapCap > phys {
		tapCap = phys
	}
	return tapCap
}

// rivalScore derives the rival's tap count from the commit-reveal
// seed: base pace scaled by elapsed and by a seed factor of
// 85%..130%. The seed's entropy checkpoint is recorded after the
// player commits their tap count, so the score is unknown at commit.
func rivalScore(t *Tavern, d *DuelState, elapsed int64, seed uint64) int {
	_, base, _, _ := rivalInfo(d.RivalID)
	factor := 85 + int(seed%46) // 85..130 percent
	score := base * int(elapsed) / 10 * factor / 100
	if score < 0 {
		score = 0
	}
	return score
}

func StartDuel(cur realm, rivalID int) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(rivalID >= 0 && rivalID < 4, "Rival id must be 0..3.")
	require(t.Duel == nil, "A duel is already active.")
	require(rivalID <= t.HighestRivalBeaten+1, "Beat the previous rival first.")
	require(blocksPerSeason-height%blocksPerSeason > duelWindowBlocks,
		"Festival closing — duels reopen next season.")
	if t.HasDueled {
		require(height-t.LastDuelHeight >= duelCooldown,
			"Duel cooldown: wait "+amount(t.LastDuelHeight+duelCooldown-height)+" more blocks.")
	}

	t.DuelCount++
	t.Duel = &DuelState{
		RivalID:    rivalID,
		OpenHeight: height,
		SeasonID:   seasonID(height),
		Nonce:      t.DuelCount,
	}
	save(key, t)
}

// CommitDuelTaps commits the player's tap count for the active duel:
// commit must be CommitOf(secret) and the tap count itself is bound
// at reveal by the cap check against the commit-time window. The
// commit must land within the duel window (H+1..H+duelWindowBlocks);
// the rival's score is seeded by the entropy checkpoint of the epoch
// after the commit, so taps are chosen blind to the rival's pace.
func CommitDuelTaps(cur realm, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Duel != nil, "No active duel.")
	d := t.Duel
	require(height > d.OpenHeight, "Taps can be committed from the next block.")
	require(!d.HasCommit, "Tap count already committed for this duel.")
	require(height <= d.OpenHeight+duelWindowBlocks,
		"Duel window closed; reveal to settle as expired.")

	d.Commit = commit
	d.HasCommit = true
	d.CommitHeight = height
	d.TargetEpoch = targetEpochFor(height)
	save(key, t)
}

// RevealDuel settles the active duel. The secret must match the
// commit made in CommitDuelTaps and taps must fit the rival-relative
// cap for the commit-time window. The player wins when taps exceed
// the rival's seed-derived score. A duel with no commit inside its
// window, or revealed after the reveal window, expires as a loss.
func RevealDuel(cur realm, secret string, taps int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Duel != nil, "No active duel.")
	d := t.Duel
	require(height > d.OpenHeight, "Duel can settle from the next block.")

	expire := func() string {
		t.Duel = nil
		t.DuelLosses++
		t.LastDuelHeight = height
		t.HasDueled = true
		save(key, t)
		return "expired"
	}
	if !d.HasCommit {
		require(height > d.OpenHeight+duelWindowBlocks,
			"Commit your tap count first (CommitDuelTaps), then reveal.")
		return expire()
	}
	if revealExpired(d.OpenHeight, height) {
		return expire()
	}
	requireCommit(secret, d.Commit)

	elapsed := d.CommitHeight - d.OpenHeight
	require(taps >= 0, "Taps cannot be negative.")
	require(taps <= duelTapCap(d.RivalID, elapsed),
		"Tap count exceeds the cap for this rival and window ("+number(duelTapCap(d.RivalID, elapsed))+").")

	seed := gameSeed("GTK/DUEL/V2", secret, d.TargetEpoch, t.Owner.String(), d.Nonce, number(d.RivalID))
	rival := rivalScore(t, d, elapsed, seed)
	_, _, prize, scorePrize := rivalInfo(d.RivalID)
	t.Duel = nil
	t.LastDuelHeight = height
	t.HasDueled = true

	if taps > rival {
		t.DuelWins++
		if d.RivalID > t.HighestRivalBeaten {
			t.HighestRivalBeaten = d.RivalID
		}
		credit(t, prize, false)
		if d.SeasonID == t.SeasonID {
			t.Score += scorePrize
			t.ScoreHeight = height
		}
		save(key, t)
		updateLeaderboard(t)
		return "win"
	}
	t.DuelLosses++
	credit(t, duelConsolation, false)
	save(key, t)
	return "lose"
}

// ---- Side games: Gnome Dice, High-Low Cards ----
//
// Casual tavern side games adapted to the tavern theme. In-game coins
// only — coins cannot leave the game, so nothing here is real-money
// gambling. The v1 Lucky Barrel Slots were removed in v2 (the demo
// dropped them first). Outcomes derive from the commit-reveal seed
// (player secret + post-commit entropy checkpoint): no outcome is
// computable when the bet is placed, and abandoning a committed game
// forfeits the bet. Expected returns (optimal play where relevant):
// dice ≈90.4%, high-low ≈91.3% — a documented house edge in every
// game, so side games are entertainment, not a coin farm.

func validBet(bet int64) {
	require(bet == 5 || bet == 10 || bet == 25, "Bet must be 5, 10, or 25 coins.")
}

// diceRoll draws one die (1..6) from the commit-reveal seed.
func diceRoll(seed uint64, who string, idx int) int {
	return int(mixHash(hash64("GTK/DICE/V2", strconv.FormatUint(seed, 10), who, number(idx)))%6) + 1
}

func diceRolls(seed uint64) (int, int, int, int) {
	return diceRoll(seed, "player", 0),
		diceRoll(seed, "player", 1),
		diceRoll(seed, "rival", 0),
		diceRoll(seed, "rival", 1)
}

// diceOutcome settles a roll. The rival gnome's dice carry a documented
// +1 house die (the house edge): player total must beat rival total + 1.
// Returns (total-return multiplier, result): win 2×, doubles win 4×,
// tie refunds the bet (1×), lose 0. Expected return ≈90.4%.
func diceOutcome(p1, p2, r1, r2 int) (int, string) {
	player := p1 + p2
	rival := r1 + r2 + 1
	switch {
	case player > rival && p1 == p2:
		return 4, "doubles"
	case player > rival:
		return 2, "win"
	case player == rival:
		return 1, "tie"
	default:
		return 0, "lose"
	}
}

// RollDice opens a dice roll. commit is CommitOf(secret); the dice
// derive from the secret plus the entropy checkpoint recorded after
// this call, so they are not computable when the bet is placed.
func RollDice(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	require(t.Dice == nil, "A dice roll is already active.")
	spend(t, bet)
	t.DiceCount++
	t.Dice = &DiceState{Bet: bet, OpenHeight: height, Nonce: t.DiceCount, Commit: commit, TargetEpoch: targetEpochFor(height)}
	save(key, t)
}

// SettleDice reveals the secret and settles the roll. Settling after
// the reveal window forfeits the bet.
func SettleDice(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Dice != nil, "No active dice roll.")
	d := t.Dice
	require(height > d.OpenHeight, "Dice can settle from the next block.")
	if revealExpired(d.OpenHeight, height) {
		t.Dice = nil
		t.DiceLosses++
		t.LastGame = "dice: roll expired, bet lost."
		save(key, t)
		return "expired"
	}
	requireCommit(secret, d.Commit)
	seed := gameSeed("GTK/DICE/SEED/V2", secret, d.TargetEpoch, t.Owner.String(), d.Nonce)

	p1, p2, r1, r2 := diceRolls(seed)
	mult, result := diceOutcome(p1, p2, r1, r2)
	payout := d.Bet * int64(mult)
	t.Dice = nil
	switch result {
	case "win", "doubles":
		t.DiceWins++
	case "tie":
		t.DiceTies++
	default:
		t.DiceLosses++
	}
	if payout > 0 {
		credit(t, payout, false)
	}
	out := "player " + number(p1) + "+" + number(p2) + " vs rival " + number(r1) + "+" + number(r2) +
		" (+1 house die) — " + result + ", payout " + amount(payout) + " coins"
	t.LastGame = "dice: " + out + "."
	save(key, t)
	return out
}

// highLowCard draws a card rank 1..13 from the commit-reveal seed.
// draw is 0 for the opening card and streak+1 for each guess. The
// whole shoe is fixed at reveal; no draw depends on submission height.
func highLowCard(seed uint64, draw int) int {
	return int(mixHash(hash64("GTK/HIGHLOW/V2", strconv.FormatUint(seed, 10),
		number(draw)))%13) + 1
}

// highLowMult100 is the cash-out multiplier (×100) by correct-guess
// streak. The ladder is set below fair odds so optimal play returns
// ≈91.3%: at every rung the ladder pays less than the true cumulative
// odds of reaching it, which is the house edge.
func highLowMult100(streak int) int64 {
	switch {
	case streak >= 6:
		return 650
	case streak == 5:
		return 450
	case streak == 4:
		return 300
	case streak == 3:
		return 200
	case streak == 2:
		return 150
	case streak == 1:
		return 120
	default:
		return 100
	}
}

// StartHighLow opens a high-low game with a secret commitment. The
// opening card is dealt at RevealHighLow, once the entropy checkpoint
// after this call exists.
func StartHighLow(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	require(t.HighLow == nil, "A high-low game is already active.")
	spend(t, bet)
	t.HighLowCount++
	t.HighLow = &HighLowState{
		Bet:         bet,
		OpenHeight:  height,
		Nonce:       t.HighLowCount,
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// RevealHighLow reveals the secret, fixes the shoe seed, and deals
// the opening card. Revealing after the window forfeits the bet.
func RevealHighLow(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.HighLow != nil, "No active high-low game.")
	g := t.HighLow
	require(!g.Revealed, "High-low game already revealed.")
	if revealExpired(g.OpenHeight, height) {
		t.HighLow = nil
		t.LastGame = "high-low: reveal window expired, bet lost."
		save(key, t)
		return "expired"
	}
	requireCommit(secret, g.Commit)
	g.Seed = gameSeed("GTK/HIGHLOW/SEED/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce)
	g.Card = highLowCard(g.Seed, 0)
	g.Revealed = true
	save(key, t)
	return "card " + number(g.Card)
}

// GuessHighLow draws the next card. A correct direction extends the
// streak; a tie or wrong direction loses the pot.
func GuessHighLow(cur realm, higher bool) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.HighLow != nil, "No active high-low game.")
	g := t.HighLow
	require(g.Revealed, "Reveal the game first (RevealHighLow).")
	next := highLowCard(g.Seed, g.Streak+1)
	correct := (higher && next > g.Card) || (!higher && next < g.Card)
	if !correct {
		t.HighLow = nil
		t.LastGame = "high-low: drew " + number(next) + " against " + number(g.Card) + " — pot lost."
		save(key, t)
		return "lose"
	}
	g.Card = next
	g.Streak++
	save(key, t)
	return "streak " + number(g.Streak)
}

// CashOutHighLow pays bet × the current ladder multiplier. At least one
// correct guess is required (no free look at the opening card).
func CashOutHighLow(cur realm) {
	t, key := owned(cur)
	syncSeason(t, runtime.ChainHeight())
	syncDay(t, runtime.ChainHeight())

	require(t.HighLow != nil, "No active high-low game.")
	g := t.HighLow
	require(g.Streak >= 1, "Make at least one correct guess before cashing out.")
	payout := g.Bet * highLowMult100(g.Streak) / 100
	t.HighLow = nil
	credit(t, payout, false)
	t.LastGame = "high-low: cashed out at streak " + number(g.Streak) + " for " + amount(payout) + " coins."
	save(key, t)
}

// ---- Party games (AI 포차): 31 Game, Up-Down, 369 ----
//
// Classic Korean drinking games, played against AI gnome rivals for
// in-game coins instead of drinks. AI moves derive from the game's
// commit-reveal seed (player secret + entropy checkpoint recorded
// after the game opened) and the rival's personality parameters.
// The seed is fixed before the first move and no AI roll depends on
// the height at which the player submits a move, so submission
// timing cannot be ground. Play calls take the secret each time and
// verify it against the commitment made at game start.
//
// 취기 (drunkenness): losing a party game +1, winning −1 (min 0). At 5
// the tavern must rest: party games lock for 600 blocks, then 취기
// resets to 2. One party game may be active at a time.

// partyRival returns (name, mistake percent, BR31 win score) for a
// party rival personality.
func partyRival(id int) (string, int, int64) {
	switch id {
	case 0:
		return "고수 Master Gosu", 2, 30
	case 1:
		return "허당 Clumsy Heodang", 25, 10
	case 2:
		return "승부욕 Competitive Seungbu", 10, 20
	case 3:
		return "얄미운 Sly Yalmi", 8, 25
	default:
		return "초보 Newbie Chobo", 35, 5
	}
}

const partyRestBlocks int64 = 600

// syncDrunk applies the rest reset once the lockout has elapsed.
func syncDrunk(t *Tavern, height int64) {
	if t.Drunk >= 5 && height >= t.RestUntil {
		t.Drunk = 2
		t.RestUntil = 0
	}
}

func requirePartyStart(t *Tavern, height int64) {
	syncDrunk(t, height)
	require(t.BR31 == nil && t.UpDown == nil && t.G369 == nil &&
		t.Apartment == nil && t.Hunmin == nil && t.BerryGame == nil,
		"A party game is already active.")
	require(t.Drunk < 5, "Too drunk (취기 5): rest until block "+amount(t.RestUntil)+".")
}

// partyWin records a party-game win: 취기 −1, loss streak cleared.
func partyWin(t *Tavern, rivalID int) {
	t.PartyWins++
	if t.Drunk > 0 {
		t.Drunk--
	}
	t.LastPartyRival = rivalID
	t.PartyLossStreak = 0
}

// partyLose records a party-game loss: 취기 +1 (lockout at 5), loss
// streak tracked per rival for 승부욕's rematch bonus.
func partyLose(t *Tavern, rivalID int, height int64) {
	t.PartyLosses++
	if t.LastPartyRival == rivalID {
		t.PartyLossStreak++
	} else {
		t.LastPartyRival = rivalID
		t.PartyLossStreak = 1
	}
	t.Drunk++
	if t.Drunk >= 5 {
		t.Drunk = 5
		t.RestUntil = height + partyRestBlocks
	}
}

// br31Key reports whether n is a 31 Game key number (2,6,...,30).
func br31Key(n int) bool {
	return n >= 2 && n <= 30 && n%4 == 2
}

// br31OptimalMove returns the move that lands on the next key number,
// or 0 when the AI already sits on a key (no winning move exists).
func br31OptimalMove(count int) int {
	for k := count + 1; k <= 30; k++ {
		if br31Key(k) {
			if k-count <= 3 {
				return k - count
			}
			return 0
		}
	}
	return 0
}

// aiBR31Move computes the AI's reply. With probability mistake% (rival
// personality + 4 per AI 취기 point, capped at 60) the AI plays a random
// 1..3 instead of the optimal key move. 얄미운 additionally slow-plays
// (bluffs) 20% of the time: when the optimal move is 3 it plays 1 to
// bait the player into overreaching.
func aiBR31Move(t *Tavern, g *BR31State, secret string) int {
	_, mistakePct, _ := partyRival(g.RivalID)
	mistakePct += 4 * g.AIDrunk
	if mistakePct > 60 {
		mistakePct = 60
	}
	seed := gameSeed("GTK/BR31/AI/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce, number(g.Count))
	if int(seed%100) < mistakePct {
		return int(seed/100%3) + 1
	}
	move := br31OptimalMove(g.Count)
	if move == 0 {
		// Sitting on a key: no winning move; play 1..3 but never volunteer 31 early.
		move = int(seed/100%3) + 1
		if g.Count+move > 30 && g.Count < 30 {
			move = 30 - g.Count
		}
		if move < 1 {
			move = 1
		}
	}
	if g.RivalID == 3 && move == 3 && int(seed/1000%100) < 20 {
		move = 1 // bluff: slow-play instead of taking the key
	}
	return move
}

func StartBR31(cur realm, rivalID int, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	require(rivalID >= 0 && rivalID < 5, "Party rival id must be 0..4.")
	requirePartyStart(t, height)
	spend(t, bet)
	t.PartyCount++
	t.BR31 = &BR31State{RivalID: rivalID, Bet: bet, Nonce: t.PartyCount, SeasonID: seasonID(height), Commit: commit, TargetEpoch: targetEpochFor(height)}
	save(key, t)
}

// PlayBR31 says the next count (1..3) numbers. The AI replies in the
// same call. Whoever says 31 loses. A win pays 2× the bet plus season
// score by rival; 승부욕 pays a rematch bonus of +50% per consecutive
// loss against them (capped at +150%).
func PlayBR31(cur realm, secret string, count int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.BR31 != nil, "No active 31 Game.")
	require(count >= 1 && count <= 3, "Say 1, 2, or 3 numbers.")
	g := t.BR31
	requireCommit(secret, g.Commit)
	name, _, scorePrize := partyRival(g.RivalID)

	g.Count += count
	if g.Count >= 31 {
		t.BR31 = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "BR31 vs " + name + ": you said 31 and lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "lose"
	}
	if br31Key(g.Count) && g.AIDrunk < 5 {
		g.AIDrunk++ // taking a key number pressures the AI
	}

	aiMove := aiBR31Move(t, g, secret)
	g.Count += aiMove
	if g.Count >= 31 {
		streak := 0
		if t.LastPartyRival == g.RivalID {
			streak = t.PartyLossStreak
		}
		mult100 := int64(200)
		if g.RivalID == 2 {
			if streak > 3 {
				streak = 3
			}
			mult100 += 50 * int64(streak)
		}
		payout := g.Bet * mult100 / 100
		t.BR31 = nil
		partyWin(t, g.RivalID)
		credit(t, payout, false)
		if g.SeasonID == t.SeasonID {
			t.Score += scorePrize
			t.ScoreHeight = height
		}
		t.LastParty = "BR31 vs " + name + ": rival said 31 — you win " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
		save(key, t)
		updateLeaderboard(t)
		return "win"
	}
	save(key, t)
	return "count " + number(g.Count)
}

// upDownTarget derives the hidden number (1..50) from the
// commit-reveal seed: the player's secret plus the entropy checkpoint
// recorded after the game opened. At open time the checkpoint does
// not exist, so the target is not computable by the player (or anyone
// else) before the first guess. The target is recomputed from the
// secret on every guess and is never stored or rendered.
func upDownTarget(t *Tavern, g *UpDownState, secret string) int {
	seed := gameSeed("GTK/UPDOWN/TARGET/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce)
	return int(seed%50) + 1
}

// upDownMult returns the total-return multiplier by guesses used:
// ≤3 guesses 5×, ≤5 guesses 3×, ≤7 guesses 2×, 8 guesses 1× (stake back).
func upDownMult(guesses int) int64 {
	switch {
	case guesses <= 3:
		return 5
	case guesses <= 5:
		return 3
	case guesses <= 7:
		return 2
	default:
		return 1
	}
}

// StartUpDown opens an Up-Down game. commit is CommitOf(secret) for
// a client-generated secret; the target derives from that secret and
// the entropy checkpoint after this call.
func StartUpDown(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	requirePartyStart(t, height)
	spend(t, bet)
	t.PartyCount++
	t.UpDown = &UpDownState{
		Bet:         bet,
		Commit:      commit,
		OpenHeight:  height,
		Nonce:       t.PartyCount,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// GuessUpDown guesses the hidden number (1..50, at most 8 guesses).
// Returns "up", "down", or the final result with the reveal.
func GuessUpDown(cur realm, secret string, n int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.UpDown != nil, "No active Up-Down game.")
	require(n >= 1 && n <= 50, "Guess a number from 1 to 50.")
	g := t.UpDown
	requireCommit(secret, g.Commit)
	target := upDownTarget(t, g, secret)
	g.Guesses++

	if n == target {
		payout := g.Bet * upDownMult(g.Guesses)
		guesses := g.Guesses
		t.UpDown = nil
		partyWin(t, -1)
		credit(t, payout, false)
		t.LastParty = "Up-Down: correct in " + number(guesses) + " guesses — target was " + number(target) +
			" (commit verified), payout " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "correct"
	}
	if g.Guesses >= 8 {
		t.UpDown = nil
		partyLose(t, -1, height)
		t.LastParty = "Up-Down: out of guesses — target was " + number(target) + " (commit verified). 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "lose"
	}
	save(key, t)
	if n < target {
		return "up"
	}
	return "down"
}

// clapCount counts the 3/6/9 digits of a number (0, 1, or 2 below 100).
func clapCount(n int) int {
	c := 0
	for n > 0 {
		d := n % 10
		if d == 3 || d == 6 || d == 9 {
			c++
		}
		n /= 10
	}
	return c
}

// ai369Mistakes reports whether the AI fumbles its number, by its
// personality mistake rate over a block-derived roll.
func ai369Mistakes(t *Tavern, g *G369State, secret string, aiNumber int) bool {
	_, mistakePct, _ := partyRival(g.RivalID)
	roll := gameSeed("GTK/369/AI/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce, number(aiNumber)) % 100
	return int(roll) < mistakePct
}

func Start369(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	requirePartyStart(t, height)
	spend(t, bet)
	t.PartyCount++
	t.G369 = &G369State{
		RivalID:     int((t.PartyCount - 1) % 5), // rivals rotate by match
		Bet:         bet,
		Number:      1,
		Nonce:       t.PartyCount,
		SeasonID:    seasonID(height),
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

func finish369Win(t *Tavern, key string, g *G369State, survived int, height int64) string {
	payout := g.Bet + 2*int64(survived/10)
	score := int64(10) + 2*int64(survived/10)
	if survived >= 50 {
		payout += 50
		score += 20
	}
	name, _, _ := partyRival(g.RivalID)
	t.G369 = nil
	partyWin(t, g.RivalID)
	credit(t, payout, false)
	if g.SeasonID == t.SeasonID {
		t.Score += score
		t.ScoreHeight = height
	}
	t.LastParty = "369 vs " + name + ": survived to " + number(survived) + " — payout " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
	save(key, t)
	updateLeaderboard(t)
	return "win"
}

// Play369 submits the clap count (0, 1, or 2) for the current number.
// A wrong clap loses; after a correct clap the AI handles the next
// number and may fumble by its personality mistake rate. Surviving to
// 99 wins outright. Payout grows with numbers survived.
func Play369(cur realm, secret string, claps int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.G369 != nil, "No active 369 game.")
	require(claps >= 0 && claps <= 2, "Clap 0, 1, or 2 times.")
	g := t.G369
	requireCommit(secret, g.Commit)

	if claps != clapCount(g.Number) {
		name, _, _ := partyRival(g.RivalID)
		lostNumber := g.Number
		t.G369 = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "369 vs " + name + ": wrong clap on " + number(lostNumber) + " — match lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "lose"
	}
	if g.Number >= 99 {
		return finish369Win(t, key, g, 99, height)
	}
	aiNumber := g.Number + 1
	if ai369Mistakes(t, g, secret, aiNumber) {
		return finish369Win(t, key, g, aiNumber, height)
	}
	g.Number += 2
	save(key, t)
	return "number " + number(g.Number)
}

// ---- Party games, parity set: 아파트, 훈민정음, 딸기게임 ----
//
// The remaining games from the original AI 포차 source, in chain-honest
// form. 아파트 resolves two-phase like the side games (the stack
// shuffle and target floor derive from the resolve block). 훈민정음
// validates words against an on-chain dictionary set seeded at init;
// the AI replies from the same dictionary by personality. 딸기게임
// runs one exact-tap round per resolve window. All three feed the
// 취기 system like the other party games.

// apartmentHands returns the shuffled 8-hand stack for a game seed.
// Hands are owners: 0 = player, 1..3 = the AI seats. The base stack
// [0,0,1,1,2,2,3,3] is Fisher-Yates shuffled with a seed-derived
// stream; the seed is fixed only when the post-open entropy
// checkpoint exists, so the order cannot be ground by choosing a
// settle height.
func apartmentHands(seed uint64) [8]int {
	hands := [8]int{0, 0, 1, 1, 2, 2, 3, 3}
	for i := 7; i > 0; i-- {
		j := int(mixHash(hash64("GTK/APARTMENT/SHUFFLE/V2",
			strconv.FormatUint(seed, 10), number(i))) % uint64(i+1))
		hands[i], hands[j] = hands[j], hands[i]
	}
	return hands
}

// apartmentFloor derives the target floor (5..28) from a game seed.
func apartmentFloor(seed uint64) int {
	return 5 + int(mixHash(hash64("GTK/APARTMENT/FLOOR/V2",
		strconv.FormatUint(seed, 10)))%24)
}

// apartmentHit returns the owner whose hand lands on the target floor:
// floors count cyclically up the stack, so floor f hits hands[(f-1)%8].
func apartmentHit(seed uint64) (int, int) {
	floor := apartmentFloor(seed)
	hands := apartmentHands(seed)
	return hands[(floor-1)%8], floor
}

func StartApartment(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	requirePartyStart(t, height)
	spend(t, bet)
	t.PartyCount++
	base := int((t.PartyCount - 1) % 5)
	t.Apartment = &ApartmentState{
		Bet:         bet,
		OpenHeight:  height,
		Nonce:       t.PartyCount,
		SeasonID:    seasonID(height),
		Rivals:      [3]int{base, (base + 1) % 5, (base + 2) % 5},
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// SettleApartment counts the floors. If the target floor lands on
// one of your hands you lose the bet and gain 취기 +1; if it lands on
// an AI hand you win 2× the bet plus 15 season score. Resolving
// after the window (H+8) loses the bet and adds 취기 +1.
// SettleApartment reveals the secret and counts the floors. The
// stack and floor derive from the commit-reveal seed, fixed once the
// post-open entropy checkpoint exists; settling after the reveal
// window forfeits the bet.
func SettleApartment(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Apartment != nil, "No active apartment game.")
	g := t.Apartment
	require(height > g.OpenHeight, "Apartment can settle from the next block.")

	if revealExpired(g.OpenHeight, height) {
		t.Apartment = nil
		partyLose(t, -1, height)
		t.LastParty = "아파트: the counting window expired — bet lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "expired"
	}
	requireCommit(secret, g.Commit)
	seed := gameSeed("GTK/APARTMENT/SEED/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce)

	hit, floor := apartmentHit(seed)
	t.Apartment = nil
	if hit == 0 {
		partyLose(t, -1, height)
		t.LastParty = "아파트: floor " + number(floor) + " landed on your hand — bet lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "lose"
	}
	name, _, _ := partyRival(g.Rivals[hit-1])
	payout := g.Bet * 2
	partyWin(t, -1)
	credit(t, payout, false)
	if g.SeasonID == t.SeasonID {
		t.Score += 15
		t.ScoreHeight = height
	}
	t.LastParty = "아파트: floor " + number(floor) + " landed on " + name + "'s hand — you win " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
	save(key, t)
	updateLeaderboard(t)
	return "win"
}

// 훈민정음 dictionary: five initial pairs with two-syllable Korean
// words, seeded into an AVL set (word → pair) at init. The word lists
// come from the original AI 포차 source.
func hunminInitials(pair int) string {
	switch pair {
	case 0:
		return "ㄱㅅ"
	case 1:
		return "ㅅㄱ"
	case 2:
		return "ㅂㅅ"
	case 3:
		return "ㄷㅅ"
	default:
		return "ㅈㅅ"
	}
}

func hunminWords(pair int) string {
	switch pair {
	case 0:
		return "가수 감사 간식 가슴 가시 가스 가상 검사 검색 계산 고수 고생 고속 곡식 공사 공손 교실 교수 교사 국수 국산 국세 군사 군수 귀신 기상 기습 기생 기술 기수 기사 개수 개선 개성 결심 결석 결승 금속 금식 급식 급수 감성 감수 강사 강산 강수 경사 경선 경상 경수 경솔 구슬 구석 구상 구속 구실 구술 구성"
	case 1:
		return "사과 사고 사기 사극 사계 사격 사각 사교 산길 산골 살구 삼각 상가 상금 상관 상급 상권 생강 생각 생계 생기 서기 서구 선거 성격 성공 성과 성게 세금 세기 세균 소금 소각 소견 소굴 소극 소감 손길 송금 수건 수고 수갑 수강 수국 수기 수군 수감 수급 수거 습관 시간 시계 시골 시각 식구 식기 식객 신경 신기 신곡 신간 신고 실감 실기 실권 실금 싱글"
	case 2:
		return "박수 방송 방석 방식 방심 방수 방사 방세 방생 보석 보수 보상 보신 보스 복수 복사 복식 복선 부상 부식 부수 부사 부스 부실 부심 부산 비서 비상 비수 비소 비슷 비속 빙수 빙산 분식 분수 분실 분신 분쇄 분산 분석 반사 반성 반수 반신 반석 반숙 백수 백신 백색 백숙 백서 배수 배식 배상 배송 배신 배설 배선 배속 버섯 버스 벌새 변신 변색 변심 변수 병사 병실 병상"
	case 3:
		return "다시 다섯 다수 다식 다소 다산 단서 단속 단수 단식 단순 단신 달성 담소 담수 답사 대상 대사 대수 대시 대신 대선 대세 대식 대성 대소 대손 대승 도서 도시 도사 도수 도심 도식 도색 독서 독사 독신 독성 독수 동생 동시 동사 동산 동상 동선 동심 동성 두상 두수 등산 등식 등속"
	default:
		return "장사 장소 장수 장식 장신 장성 장세 정수 정식 정신 정성 정상 정서 정사 정산 정선 정석 정숙 정시 정승 제사 제시 제수 제설 제습 조상 조사 조선 조수 조식 조심 조성 조석 조세 조숙 조신 주소 주사 주식 주스 주석 주상 주선 주성 주신 주술 주산 주심 준수 중식 중심 중상 중성 중세 중수 즉석 즉시 지식 지성 지상 지수 지시 지선 지사 지석 진실 진심 진상 진술 진수 진사 진선 질서 질소 질식"
	}
}

var hunminDict avl.Tree
var hunminSeeded bool

func seedHunmin() {
	if hunminSeeded {
		return
	}
	hunminDict = avl.Tree{}
	for pair := 0; pair < 5; pair++ {
		for _, w := range strings.Split(hunminWords(pair), " ") {
			hunminDict.Set(w, pair)
		}
	}
	hunminSeeded = true
}

func init() {
	seedHunmin()
}

// hunminWordPair looks a word up in the dictionary set.
func hunminWordPair(word string) (int, bool) {
	seedHunmin()
	v := hunminDict.Get(word)
	if v == nil {
		return -1, false
	}
	return v.(int), true
}

func hunminUsed(g *HunminState, word string) bool {
	for _, w := range g.Used {
		if w == word {
			return true
		}
	}
	return false
}

// hunminCandidates lists the pair's dictionary words not yet used.
func hunminCandidates(g *HunminState) []string {
	out := []string{}
	for _, w := range strings.Split(hunminWords(g.Pair), " ") {
		if !hunminUsed(g, w) {
			out = append(out, w)
		}
	}
	return out
}

func StartHunmin(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	requirePartyStart(t, height)
	seedHunmin()
	spend(t, bet)
	t.PartyCount++
	pair := int(mixHash(hash64("GTK/HUNMIN/PAIR", t.Owner.String(),
		strconv.FormatUint(t.PartyCount, 10), amount(height))) % 5)
	t.Hunmin = &HunminState{
		RivalID:     int((t.PartyCount - 1) % 5),
		Bet:         bet,
		Pair:        pair,
		Nonce:       t.PartyCount,
		SeasonID:    seasonID(height),
		Deadline:    height + hunminTurnWindow,
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// SubmitWord plays one 훈민정음 turn. The word must be in the
// dictionary for the match's initial pair and unused this match;
// invalid or duplicate words are rejected (the transaction fails and
// you may retry). After your word the AI replies from the remaining
// dictionary — it fails when no words remain or on its personality
// mistake roll, and then you win 2× the bet plus the rival's score
// prize. Submitting after the turn deadline (120 blocks from the
// last exchange) settles the match as a timeout loss, so an abandoned
// match can always be closed by submitting once more.
func SubmitWord(cur realm, secret string, word string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Hunmin != nil, "No active 훈민정음 game.")
	g := t.Hunmin
	requireCommit(secret, g.Commit)
	name, mistakePct, scorePrize := partyRival(g.RivalID)

	if height > g.Deadline {
		t.Hunmin = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "훈민정음 vs " + name + ": no answer in time — match lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "timeout"
	}

	pair, ok := hunminWordPair(word)
	require(ok && pair == g.Pair,
		"Word is not in the dictionary for "+hunminInitials(g.Pair)+".")
	require(!hunminUsed(g, word), "Word already used in this match.")
	g.Used = append(g.Used, word)

	cands := hunminCandidates(g)
	aiFails := len(cands) == 0
	if !aiFails {
		roll := gameSeed("GTK/HUNMIN/AI/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce, number(len(g.Used))) % 100
		if int(roll) < mistakePct {
			aiFails = true
		}
	}
	if aiFails {
		payout := g.Bet * 2
		t.Hunmin = nil
		partyWin(t, g.RivalID)
		credit(t, payout, false)
		if g.SeasonID == t.SeasonID {
			t.Score += scorePrize
			t.ScoreHeight = height
		}
		t.LastParty = "훈민정음 vs " + name + ": the AI ran out of words — you win " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
		save(key, t)
		updateLeaderboard(t)
		return "win"
	}

	aiWord := cands[int(gameSeed("GTK/HUNMIN/PICK/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce, number(len(g.Used)))%uint64(len(cands)))]
	g.Used = append(g.Used, aiWord)
	g.Deadline = height + hunminTurnWindow
	save(key, t)
	return aiWord
}

// berryTarget derives a round's strawberry count (1..5) from the
// game's commit-reveal seed.
func berryTarget(seed uint64, round int) int {
	return int(mixHash(hash64("GTK/BERRY/TARGET/V2",
		strconv.FormatUint(seed, 10), number(round)))%5) + 1
}

func StartBerry(cur realm, bet int64, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)
	validBet(bet)
	requirePartyStart(t, height)
	spend(t, bet)
	t.PartyCount++
	t.BerryGame = &BerryState{
		RivalID:     int((t.PartyCount - 1) % 5),
		Bet:         bet,
		Round:       1,
		Nonce:       t.PartyCount,
		SeasonID:    seasonID(height),
		OpenHeight:  height,
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// RevealBerry reveals the secret, fixes the game seed, and shows the
// round-1 target. Revealing after the window forfeits the bet.
func RevealBerry(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.BerryGame != nil, "No active 딸기게임.")
	g := t.BerryGame
	require(!g.Revealed, "Berry game already revealed.")
	if revealExpired(g.OpenHeight, height) {
		t.BerryGame = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "딸기게임: reveal window expired — match lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "expired"
	}
	requireCommit(secret, g.Commit)
	g.Seed = gameSeed("GTK/BERRY/SEED/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce)
	g.Target = berryTarget(g.Seed, 1)
	g.Revealed = true
	g.OpenHeight = height
	save(key, t)
	return "target " + number(g.Target)
}

// SubmitBerry submits your tap count for the current round, in blocks
// H+1..H+8 after the round opened. Anything but the exact target
// loses immediately. On an exact count the AI must also survive the
// round (personality mistake roll): an AI fumble — or surviving all
// 10 rounds — wins 3× the bet plus 15 season score.
func SubmitBerry(cur realm, taps int) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.BerryGame != nil, "No active 딸기게임.")
	require(taps >= 0, "Taps cannot be negative.")
	g := t.BerryGame
	require(g.Revealed, "Reveal the game first (RevealBerry).")
	name, mistakePct, _ := partyRival(g.RivalID)
	require(height > g.OpenHeight, "Berry round can resolve from the next block.")

	if height > g.OpenHeight+gameWindowBlocks {
		t.BerryGame = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "딸기게임 vs " + name + ": round " + number(g.Round) + " expired — match lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "expired"
	}
	if taps != g.Target {
		t.BerryGame = nil
		partyLose(t, g.RivalID, height)
		t.LastParty = "딸기게임 vs " + name + ": tapped " + number(taps) + " for a target of " + number(g.Target) + " — match lost. 취기 " + number(t.Drunk) + "."
		save(key, t)
		return "lose"
	}

	roll := mixHash(hash64("GTK/BERRY/AI/V2",
		strconv.FormatUint(g.Seed, 10), number(g.Round))) % 100
	if int(roll) < mistakePct || g.Round >= berryRounds {
		payout := g.Bet * 3
		round := g.Round
		t.BerryGame = nil
		partyWin(t, g.RivalID)
		credit(t, payout, false)
		if g.SeasonID == t.SeasonID {
			t.Score += 15
			t.ScoreHeight = height
		}
		t.LastParty = "딸기게임 vs " + name + ": survived round " + number(round) + " — you win " + amount(payout) + " coins. 취기 " + number(t.Drunk) + "."
		save(key, t)
		updateLeaderboard(t)
		return "win"
	}

	g.Round++
	g.Target = berryTarget(g.Seed, g.Round)
	g.OpenHeight = height
	save(key, t)
	return "round " + number(g.Round)
}

// ---- Attendance gacha ----
//
// Tickets come only from attendance streaks (7-day streak +1 ticket,
// 30-day streak +5; see syncDay). Tickets can never be bought with
// coins or GNOT and prizes are in-game growth rewards with published
// probabilities: 5 coins 50%, 15 coins 30%, 40 coins 12%, 100 coins
// 6%, 250 coins 2%. The tier derives from the commit-reveal seed, so
// it is not computable when the ticket is spent; abandoning a draw
// forfeits the ticket (no redraw grinding).

func gachaPrize(roll uint64) int64 {
	switch {
	case roll < 5000:
		return 5
	case roll < 8000:
		return 15
	case roll < 9200:
		return 40
	case roll < 9800:
		return 100
	default:
		return 250
	}
}

// DrawGacha spends one attendance ticket and commits a secret hash.
func DrawGacha(cur realm, commit uint64) {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncAll(t, height)

	require(t.Gacha == nil, "A gacha draw is already active.")
	require(t.GachaTickets > 0, "No gacha tickets. Tickets come from attendance streaks (7 days = 1, 30 days = 5).")
	t.GachaTickets--
	t.GachaCount++
	t.Gacha = &GachaState{
		OpenHeight:  height,
		Nonce:       t.GachaCount,
		SeasonID:    seasonID(height),
		Commit:      commit,
		TargetEpoch: targetEpochFor(height),
	}
	save(key, t)
}

// RevealGacha reveals the secret and pays the prize tier. Revealing
// after the window forfeits the ticket.
func RevealGacha(cur realm, secret string) string {
	t, key := owned(cur)
	height := runtime.ChainHeight()
	syncSeason(t, height)
	syncDay(t, height)

	require(t.Gacha != nil, "No active gacha draw.")
	g := t.Gacha
	if revealExpired(g.OpenHeight, height) {
		t.Gacha = nil
		t.LastGame = "gacha: reveal window expired, ticket lost."
		save(key, t)
		return "expired"
	}
	requireCommit(secret, g.Commit)
	seed := gameSeed("GTK/GACHA/V2", secret, g.TargetEpoch, t.Owner.String(), g.Nonce)
	prize := gachaPrize(seed % 10000)
	t.Gacha = nil
	credit(t, prize, false)
	t.LastGame = "gacha: won " + amount(prize) + " coins."
	save(key, t)
	return "prize " + amount(prize)
}

// ---- Render ----

func customerTypeName(ctype int) string {
	switch ctype {
	case custMiner:
		return "Miner"
	case custBeekeeper:
		return "Beekeeper"
	case custBard:
		return "Bard"
	default:
		return "Traveler"
	}
}

// projectedCustomers computes the read-only customer view at a height
// without mutating stored state. It runs the same simulation as
// syncCustomers, so the seqs and identities shown here are exactly what
// the next sync will materialize.
func projectedCustomers(t *Tavern, height int64) []Customer {
	seated, _, _ := simulateCustomers(t, height)
	return seated
}

// shortAddress renders an address as first 6 + last 4 characters for
// secondary display next to a keeper's name.
func shortAddress(addr string) string {
	if len(addr) <= 12 {
		return addr
	}
	return addr[:6] + "…" + addr[len(addr)-4:]
}

// keeperLabel is the leaderboard display for one row: the keeper's
// chosen name first, with the shortened address as secondary text.
// Names are user-controlled, so they are markdown-escaped; rows from
// before names existed fall back to the shortened address alone.
func keeperLabel(e LeaderEntry) string {
	short := escapeMarkdown(shortAddress(e.Addr))
	if e.Name == "" {
		return "`" + short + "`"
	}
	return escapeMarkdown(e.Name) + " (`" + short + "`)"
}

func leaderboardMarkdown(entries []LeaderEntry, title string) string {
	lines := []string{"## " + title, "", "| Rank | Keeper | Score | Matched |", "| --- | --- | ---: | ---: |"}
	for i, e := range entries {
		lines = append(lines, "| "+number(i+1)+" | "+keeperLabel(e)+" | "+amount(e.Score)+" | "+number(e.Matched)+" |")
	}
	if len(entries) == 0 {
		lines = append(lines, "| — | No scores yet | 0 | 0 |")
	}
	return strings.Join(lines, "\n")
}

func questName(cat, idx int) string {
	names := [3][3]string{
		{"Open for Business (8 sales)", "Happy Regulars (5 matched sales)", "Busy Counter (12 sales)"},
		{"Fresh Kettles (collect 3 batches)", "House Special (collect 2 highest-recipe batches)", "Stock the Cellar (collect 5 batches)"},
		{"Steady Hands (5 Good-or-better)", "Nice Slide (3 Great-or-better)", "Foam Artist (2 Perfect)"},
	}
	return names[cat][idx]
}

func upgradeLine(kind string, level, max int, t *Tavern) string {
	if level >= max {
		return "| " + kind + " | " + number(level) + " | Maximum reached |"
	}
	return "| " + kind + " | " + number(level) + " → " + number(level+1) + " | " + amount(upgradeCost(kind, t)) + " coins |"
}

// chainMarkdown renders the chain-store management section: store
// count and venue tier, customer tier effects, pending passive
// income, and the next store's cost and gates.
func chainMarkdown(t *Tavern, height int64) []string {
	tierName, pricePct, patiencePct, vipPct := customerTier(t.Stores)
	lines := []string{
		"## Chain stores (체인점)",
		"",
		"Stores: **" + number(t.Stores) + " / " + number(maxStores) + "** — " + storeTierName(t.Stores) +
			". Customer tier: **" + tierName + "** (prices ×" + amount(pricePct) + "%, patience ×" +
			amount(patiencePct) + "%, VIP arrivals " + number(vipPct) + "%).",
		"",
		"Passive income: **" + amount(dailyChainRate(t.Stores)) + " coins/day** from stores 2+ " +
			"(per store: 8 / 14 / 22 / 35 / 55 by index band). Pending: **" +
			amount(pendingChainIncome(t, height)) + " coins** (" + amount(chainClaimDays(t, height)) +
			" of max " + amount(chainClaimCapDays) + " days accrued) — collect with `ClaimChainIncome()`. " +
			"Lifetime chain income: " + amount(t.ChainEarned) + " coins.",
		"",
	}
	if t.Stores >= maxStores {
		lines = append(lines, "The chain is complete — all 30 stores are open.", "")
		return lines
	}
	n := t.Stores + 1
	gate := "season score " + amount(storeScoreGate(n)) + " (you have " + amount(t.Score) + ")"
	if need := storeRivalGate(n); need >= 0 {
		name, _, _, _ := rivalInfo(need)
		if t.HighestRivalBeaten >= need {
			gate += "; district unlocked (rival " + name + " beaten)"
		} else {
			gate += "; district locked — beat rival shop owner " + name + " in a CHUG DUEL first"
		}
	}
	lines = append(lines,
		"Next store ("+number(n)+", "+storeTierName(n)+"): **"+amount(storeCost(n))+" coins** — cost is 200 × n^1.6. "+
			"Requirements: "+gate+". Open it with `OpenStore()` (pending chain income settles first).",
		"",
		"Venue tiers: 1 포장마차 · 3 동네 술집 · 5 이자카야 · 10 감성 주점 · 20 루프탑 바 · 30 프랜차이즈 본사. "+
			"Customer tiers: 1–2 학생 (×1.0) · 3–5 직장인 (×1.5) · 6–10 연예인 (×2.5) · 11+ 재벌 (×4).",
		"",
	)
	return lines
}

func goldenLine(height int64) string {
	active, blocks := goldenStatus(height)
	if active {
		return "**Golden Hour is on** — tips ×2 for rounds opened in the next " + amount(blocks) + " blocks."
	}
	return "Golden Hour (tips ×2) starts in " + amount(blocks) + " blocks."
}

func specialLine(height int64) string {
	special := specialDrinkForDay(dayID(height))
	return "Today's Special: **" + drinkName(special) + "** (+" + amount(specialBonus(special)) + " coins per sale)."
}

func tavernMarkdown(t *Tavern, height int64) string {
	featured, bonus, festivalName := festivalFor(seasonID(height))
	customers := projectedCustomers(t, height)
	// Displayed combo matches what the next round would snapshot: with
	// no round active, a streak idle past the reset window already
	// reads as 0. During a round the snapshot governs, so show it.
	comboShown := t.Combo
	maskShown := t.MilestoneMask
	if t.Round != nil {
		comboShown = t.Round.ComboAtOpen
	} else if effectiveCombo(t, height) == 0 && t.Combo > 0 {
		comboShown = 0
		maskShown = 0
	}

	keeper := "`" + t.Owner.String() + "`"
	if t.Name != "" {
		keeper = "**" + escapeMarkdown(t.Name) + "** (`" + t.Owner.String() + "`)"
		if t.Gender == 1 {
			keeper += " · Female"
		} else if t.Gender == 2 {
			keeper += " · Male"
		}
	}
	lines := []string{
		"# Pocha Tycoon: God of Drinking Games",
		"",
		"Keeper: " + keeper,
		"",
		"Block **" + amount(height) + "** · Day **" + amount(dayID(height)) +
			"** · Season **" + amount(seasonID(height)) + "** (" + festivalName +
			": " + drinkName(featured) + " +" + amount(bonus) + " coins)",
		"",
		goldenLine(height) + " " + specialLine(height),
		"",
		"## Tavern status",
		"",
		"| Stat | Value |",
		"| --- | ---: |",
		"| Coins | " + amount(t.Coins) + " |",
		"| Lifetime service earnings | " + amount(t.Lifetime) + " |",
		"| Lifetime sales | " + amount(t.LifetimeSales) + " |",
		"| Seasonal score | " + amount(t.Score) + " |",
		"| Chain stores | " + number(t.Stores) + " (" + storeTierName(t.Stores) + ") |",
		"| Customer tier | " + customerTierName(t.Stores) + " |",
		"| Tables | level " + number(t.TablesLevel) + " (capacity " + number(tableCapacity(t.TablesLevel)) + ") |",
		"| Brewery | level " + number(t.BreweryLevel) + " (" + number(t.BreweryLevel) + " slots) |",
		"| Reputation | level " + number(t.ReputationLevel) + " (+" + amount(reputationBonus(t.ReputationLevel)) + "/sale) |",
		"| Combo streak | " + number(comboShown) + " |",
		"| Best combo | " + number(t.BestCombo) + " |",
		"",
		"## Inventory",
		"",
		"| Ingredient | Owned | Price |",
		"| --- | ---: | ---: |",
		"| barley | " + number(t.Barley) + " | 2 |",
		"| hops | " + number(t.Hops) + " | 2 |",
		"| honey | " + number(t.Honey) + " | 4 |",
		"| berries | " + number(t.Berries) + " | 3 |",
		"",
		"| Drink | Mugs | Batch recipe | Brew blocks | Price | Unlock |",
		"| --- | ---: | --- | ---: | ---: | --- |",
		"| ale | " + number(t.Ale) + " | 2 barley + 2 hops | 30 | 6 | Brewery 1 |",
		"| mead | " + number(t.Mead) + " | 1 barley + 3 honey | 90 | 12 | Brewery 2 |",
		"| berry | " + number(t.Berry) + " | 4 berries + 2 honey | 180 | 18 | Brewery 3 |",
		"",
		"Each batch makes 3 mugs. Brew time scales with brewery level (100/95/90/80/70%).",
		"",
		"## Brewing",
		"",
		"| Drink | Ready block | Blocks remaining |",
		"| --- | ---: | --- |",
	}
	for _, j := range t.Jobs {
		rem := j.Ready - height
		status := "Ready — call CollectBrews()"
		if rem > 0 {
			status = amount(rem)
		}
		lines = append(lines, "| "+drinkName(j.Drink)+" | "+amount(j.Ready)+" | "+status+" |")
	}
	if len(t.Jobs) == 0 {
		lines = append(lines, "| — | — | No active batches |")
	}

	lines = append(lines, "", "## Waiting customers", "",
		"| Seq | Customer | Prefers | Leaves in |", "| ---: | --- | --- | ---: |")
	for _, c := range customers {
		pref := "any"
		if p := customerPreferred(c.Type); p >= 0 {
			pref = drinkName(p)
		}
		name := customerTypeName(c.Type)
		if c.VIP {
			name += " ★VIP"
			pref = drinkName(c.WantDrink) + " (3× price)"
		}
		left := c.Arrival + patienceAt(c, t.Stores) - height
		if left < 0 {
			left = 0
		}
		note := amount(left) + " blocks"
		if c.Reserved {
			note = "being served"
		}
		lines = append(lines, "| "+strconv.FormatUint(c.Seq, 10)+" | "+name+" | "+pref+" | "+note+" |")
	}
	if len(customers) == 0 {
		lines = append(lines, "| — | Nobody waiting | — | — |")
	}

	lines = append(lines, "", "## BOUNCE serving", "")
	if t.Round != nil {
		pMax, gMax, dMax, sMax := bandThresholds(t.Round.ComboAtOpen)
		lines = append(lines,
			"Active round nonce **"+strconv.FormatUint(t.Round.Nonce, 10)+"** serving "+
				drinkName(t.Round.Drink)+" to customer "+strconv.FormatUint(t.Round.CustomerSeq, 10)+
				". Commit timing with `SubmitServeTiming("+strconv.FormatUint(t.Round.Nonce, 10)+", timing)` "+
				"by block "+amount(t.Round.OpenHeight+serveWindowBlocks)+", then `SettleServe(secret)` after the entropy checkpoint.",
			"",
			"The displayed target moves 3 positions per block; the scored center adds a ±6 checkpoint jitter fixed after your timing commit; "+
				"bands at combo "+number(t.Round.ComboAtOpen)+": Perfect ≤"+number(pMax)+" (tip 6), Great ≤"+number(gMax)+
				" (4), Good ≤"+number(dMax)+" (2), Scrape ≤"+number(sMax)+" (sale, no tip), Spill beyond (no sale). "+
				"Past combo 10 the zone narrows in steps of 5 combo; Perfect never needs better than distance 1.",
		)
	} else {
		pMax, gMax, dMax, sMax := bandThresholds(comboShown)
		lines = append(lines,
			"Open a round with `OpenServe(customerSeq, \"ale\", commit)`, commit timing with `SubmitServeTiming(nonce, timing)`, then `SettleServe(secret)`. "+
				"with timing 0–100 in blocks H+1..H+8. The mug is consumed when the round opens. "+
				"At combo "+number(comboShown)+" the bands are Perfect ≤"+number(pMax)+", Great ≤"+number(gMax)+
				", Good ≤"+number(dMax)+", Scrape ≤"+number(sMax)+".",
		)
	}
	nextMilestone := "all combo milestones claimed this streak"
	for i := 0; i < 3; i++ {
		threshold, bonus := comboMilestone(i)
		if maskShown&(1<<uint(i)) == 0 {
			nextMilestone = "next combo milestone: reach combo " + number(threshold) + " for +" + amount(bonus) + " coins"
			break
		}
	}
	lines = append(lines, "", "Last result: **"+t.LastServe+"**", "",
		"Combo milestones pay 15/40/100 coins at combo 5/10/20, once per streak — "+nextMilestone+". Best combo: "+number(t.BestCombo)+".", "")

	lines = append(lines, "## CHUG DUEL", "",
		"Record: **"+number(t.DuelWins)+"W / "+number(t.DuelLosses)+"L**", "")
	if t.Duel != nil {
		name, _, prize, _ := rivalInfo(t.Duel.RivalID)
		elapsed := height - t.Duel.OpenHeight
		lines = append(lines,
			"Duel active vs **"+name+"** (prize "+amount(prize)+" coins). Commit taps with `CommitDuelTaps(commit)` "+
				"by block "+amount(t.Duel.OpenHeight+duelWindowBlocks)+", then `RevealDuel(secret, taps)`. At this block the tap cap vs this rival is "+
				number(duelTapCap(t.Duel.RivalID, elapsed))+".", "")
	} else if t.HasDueled && height-t.LastDuelHeight < duelCooldown {
		lines = append(lines,
			"Next duel available in "+amount(t.LastDuelHeight+duelCooldown-height)+" blocks (cooldown).", "")
	} else {
		lines = append(lines, "Start a duel with `StartDuel(rivalID)`.", "")
	}
	lines = append(lines,
		"| Rival | Pace (taps/10 blocks) | Prize | State |",
		"| --- | ---: | ---: | --- |")
	for id := 0; id < 4; id++ {
		name, pace, prize, scorePrize := rivalInfo(id)
		state := "locked"
		if id <= t.HighestRivalBeaten {
			state = "beaten"
		} else if id == t.HighestRivalBeaten+1 {
			state = "available"
		}
		lines = append(lines, "| "+number(id)+": "+name+" | ≈"+number(pace)+" | "+amount(prize)+" coins + "+amount(scorePrize)+" pts | "+state+" |")
	}
	lines = append(lines, "",
		"Win by committing more taps than the rival's checkpoint-seeded score (85–130% of base pace, unknown at commit). Losing pays "+amount(duelConsolation)+" consolation coins. "+
			"The chain verifies your count fits the rival-relative cap; it cannot verify physical taps.", "")

	lines = append(lines, "## Games corner", "",
		"In-game coins only. Bets are 5 / 10 / 25 coins. Every game carries a documented house edge (dice ≈90.4%, high-low ≈91.3% expected return). "+
			"Chance games are commit-reveal: open with `commit = CommitOf(secret)`, settle with your secret after the entropy checkpoint.", "")
	lines = append(lines,
		"- **Gnome Dice**: record "+number(t.DiceWins)+"W / "+number(t.DiceLosses)+"L / "+number(t.DiceTies)+"T. "+
			"Beat the rival's total (+1 house die): win 2×, doubles win 4×, tie refunds.")
	if t.Dice != nil {
		lines = append(lines, "  Roll active (bet "+amount(t.Dice.Bet)+") — settle with `SettleDice(secret)` after the entropy checkpoint, by block "+amount(t.Dice.OpenHeight+revealWindowBlocks)+".")
	} else {
		lines = append(lines, "  Start with `RollDice(10, commit)`, then `SettleDice(secret)`.")
	}
	if t.HighLow != nil && !t.HighLow.Revealed {
		lines = append(lines,
			"- **High-Low Cards**: committed — deal the opening card with `RevealHighLow(secret)` after the entropy checkpoint.")
	} else if t.HighLow != nil {
		lines = append(lines,
			"- **High-Low Cards**: active — card **"+number(t.HighLow.Card)+"**, streak "+number(t.HighLow.Streak)+
				", cash-out now pays "+amount(t.HighLow.Bet*highLowMult100(t.HighLow.Streak)/100)+" coins. "+
				"Guess with `GuessHighLow(true|false)` or `CashOutHighLow()` (needs streak ≥1). Ties lose.")
	} else {
		lines = append(lines,
			"- **High-Low Cards**: start with `StartHighLow(10, commit)`, then `RevealHighLow(secret)`. Ladder ×1.2 / 1.5 / 2 / 3 / 4.5 / 6.5 by streak. Ties lose.")
	}
	lines = append(lines,
		"- **Attendance gacha**: streak **"+number(t.AttendStreak)+"** days, tickets **"+number(t.GachaTickets)+"**. "+
			"Tickets come only from attendance (7-day streak = 1, 30-day = 5) and prizes are growth coins (5/15/40/100/250 at 50/30/12/6/2%). "+
			"Draw with `DrawGacha(commit)`, then `RevealGacha(secret)`.")
	lines = append(lines, "", "Last game: **"+t.LastGame+"**", "")

	drunk := t.Drunk
	restNote := ""
	if drunk >= 5 {
		if height >= t.RestUntil {
			drunk = 2
		} else {
			restNote = " — resting, party games locked for " + amount(t.RestUntil-height) + " more blocks"
		}
	}
	lines = append(lines, "## Party games (AI 포차)", "",
		"Classic Korean drinking games against AI gnome rivals — for coins, not drinks. Record: **"+
			number(t.PartyWins)+"W / "+number(t.PartyLosses)+"L**. 취기 (drunkenness): **"+number(drunk)+" / 5**"+restNote+".", "")
	if t.BR31 != nil {
		name, _, _ := partyRival(t.BR31.RivalID)
		lines = append(lines, "- **31 Game** vs "+name+": count is **"+number(t.BR31.Count)+
			"**, AI 취기 "+number(t.BR31.AIDrunk)+". Say the next numbers with `PlayBR31(secret, 1..3)` — whoever says 31 loses.")
	} else if t.UpDown != nil {
		lines = append(lines, "- **Up-Down**: "+number(t.UpDown.Guesses)+" guesses used, "+number(8-t.UpDown.Guesses)+
			" left. Guess with `GuessUpDown(secret, n)` (1–50).")
	} else if t.G369 != nil {
		name, _, _ := partyRival(t.G369.RivalID)
		lines = append(lines, "- **369** vs "+name+": your number is **"+number(t.G369.Number)+
			"**. Clap once per 3/6/9 digit with `Play369(secret, claps)`.")
	} else if t.Apartment != nil {
		lines = append(lines, "- **아파트 Apartment**: stack is set (bet "+amount(t.Apartment.Bet)+
			"). Count the floors with `SettleApartment(secret)` after the entropy checkpoint, by block "+amount(t.Apartment.OpenHeight+revealWindowBlocks)+
			" — if the target floor (5–28) lands on your hand, you lose.")
	} else if t.Hunmin != nil {
		name, _, _ := partyRival(t.Hunmin.RivalID)
		lines = append(lines, "- **훈민정음** vs "+name+": initials **"+hunminInitials(t.Hunmin.Pair)+
			"**, "+number(len(t.Hunmin.Used))+" words used. Answer with `SubmitWord(secret, word)` by block "+
			amount(t.Hunmin.Deadline)+" — unused dictionary words only.")
	} else if t.BerryGame != nil {
		name, _, _ := partyRival(t.BerryGame.RivalID)
		berryNote := "Submit with `SubmitBerry(taps)` by block " + amount(t.BerryGame.OpenHeight+gameWindowBlocks) + "."
		if !t.BerryGame.Revealed {
			berryNote = "Reveal the round target with `RevealBerry(secret)` after the entropy checkpoint."
		}
		lines = append(lines, "- **딸기게임 Strawberry** vs "+name+": round **"+number(t.BerryGame.Round)+
			" / "+number(berryRounds)+"**, target **"+number(t.BerryGame.Target)+
			"** taps. "+berryNote)
	} else {
		lines = append(lines,
			"- **31 Game**: `StartBR31(rivalID, bet, commit)`, then `PlayBR31(secret, count)`. Win pays 2× + score.",
			"- **Up-Down**: `StartUpDown(bet, commit)`, then `GuessUpDown(secret, n)`. Fewer guesses pay more (5×/3×/2×/1×).",
			"- **369**: `Start369(bet, commit)`, then `Play369(secret, claps)`. Payout grows with numbers survived.",
			"- **아파트 Apartment**: `StartApartment(bet, commit)`, then `SettleApartment(secret)`. 8 stacked hands, target floor 5–28; your hand hit loses, an AI hand hit pays 2× + 15 pts.",
			"- **훈민정음**: `StartHunmin(bet, commit)`, then `SubmitWord(secret, word)`. Alternate unused dictionary words for the initials; win pays 2× + score.",
			"- **딸기게임 Strawberry**: `StartBerry(bet, commit)`, `RevealBerry(secret)`, then `SubmitBerry(taps)`. Tap the exact target count each round; survive 10 rounds (or an AI fumble) for 3× + 15 pts.")
	}
	lines = append(lines, "",
		"| Rival | Mistake rate | BR31 win score |", "| --- | ---: | ---: |")
	for id := 0; id < 5; id++ {
		name, mistake, score := partyRival(id)
		lines = append(lines, "| "+number(id)+": "+name+" | "+number(mistake)+"% | "+amount(score)+" |")
	}
	lines = append(lines, "",
		"Losing a party game adds 취기 +1, winning −1. At 취기 5 the tavern rests 600 blocks. "+
			"AI moves derive from the commit-reveal seed and these personalities — fixed before play, never ground by submission timing.", "",
		"Last party game: **"+t.LastParty+"**", "")

	lines = append(lines, "## Upgrades", "", "| Upgrade | Level | Next cost |", "| --- | ---: | ---: |")
	lines = append(lines,
		upgradeLine("tables", t.TablesLevel, maxTablesLevel, t),
		upgradeLine("brewery", t.BreweryLevel, maxBreweryLevel, t),
		upgradeLine("reputation", t.ReputationLevel, maxReputationLevel, t),
		"",
		"Reputation also requires lifetime sales: 15 / 60 / 180 / 400 for levels 2–5.",
		"",
	)

	lines = append(lines, chainMarkdown(t, height)...)

	lines = append(lines,
		"## Daily quests",
		"",
	)
	day := dayID(height)
	for cat := 0; cat < 3; cat++ {
		idx := t.Daily.QuestIdx[cat]
		progress := questProgress(t, cat)
		if !t.Daily.Init || t.Daily.Day != day {
			idx = int(hash64("GTK/QUEST/V1", t.Owner.String(), amount(day), number(cat)) % 3)
			progress = 0
		}
		target, reward := questTarget(cat, idx)
		status := number(progress) + " / " + number(target)
		if t.Daily.Init && t.Daily.Day == day && t.Daily.Claimed[cat] {
			status = "Claimed"
		} else if progress >= target {
			status += " — claim with ClaimDailyQuest(" + number(cat) + ")"
		}
		lines = append(lines, "- "+questName(cat, idx)+": "+status+" ("+amount(reward)+" coins)")
	}
	lines = append(lines,
		"",
		"Claim all three, then `ClaimDailyCompletion()` for +25 coins and +40 seasonal points.",
		"",
		"## Festival milestones (this season)",
		"",
		"- Festival Host: "+number(t.SeasonSales)+" / 40 sales → 80 coins",
		"- Local Specialty: "+number(t.SeasonFeatured)+" / 30 featured sales → 120 coins",
		"- Beloved Establishment: "+number(t.SeasonMatched)+" / 75 matched sales → 100 coins + cosmetic",
		"",
		leaderboardMarkdown(leaders, "Seasonal leaderboard (top 100)"),
	)
	return strings.Join(lines, "\n")
}

// escapeMarkdown neutralizes markdown syntax in user-controlled
// strings reflected into rendered pages (the tavern/<key> path).
func escapeMarkdown(s string) string {
	var b strings.Builder
	for _, r := range s {
		switch r {
		case '\\', '`', '*', '_', '{', '}', '[', ']', '(', ')', '#', '+', '-', '.', '!', '|', '>', '<':
			b.WriteByte('\\')
		}
		b.WriteRune(r)
	}
	return b.String()
}

// validAddressKey reports whether a Render path key looks like a
// gno.land account address (g1 + 38 bech32 chars). Non-address keys
// still render the not-found page, with the key escaped.
func validAddressKey(key string) bool {
	if len(key) != 40 || !strings.HasPrefix(key, "g1") {
		return false
	}
	for _, r := range key[2:] {
		if !(r >= '0' && r <= '9' || r >= 'a' && r <= 'z') {
			return false
		}
	}
	return true
}

// Render shows the realm overview (""), the leaderboard ("leaderboard"),
// the previous season ("previous"), or one tavern ("tavern/<address>" or a
// bare address). Render is read-only; state syncs on the next action.
func Render(path string) string {
	height := runtime.ChainHeight()
	path = strings.Trim(path, "/")

	if path == "leaderboard" {
		return "# Pocha Tycoon: God of Drinking Games\n\n" + leaderboardMarkdown(leaders, "Seasonal leaderboard (top 100)") +
			"\n\n---\n\nSupport / 문의: 81kkll9@gmail.com (bug reports and inquiries welcome)"
	}
	if path == "previous" {
		return "# Pocha Tycoon: God of Drinking Games\n\n" + leaderboardMarkdown(prevLeaders, "Previous season (final)") +
			"\n\n---\n\nSupport / 문의: 81kkll9@gmail.com (bug reports and inquiries welcome)"
	}
	if path == "" {
		featured, bonus, festivalName := festivalFor(seasonID(height))
		return "# Pocha Tycoon: God of Drinking Games\n\n" +
			"Run a tiny tavern with an oversized personality. Buy ingredients, brew " +
			"increasingly profitable drinks, land a perfect mug slide in the BOUNCE " +
			"serving game, beat your customers at Korean drinking games, and grow " +
			"a street stall into a 30-store chain (체인점).\n\n" +
			"Block **" + amount(height) + "** · Season **" + amount(seasonID(height)) +
			"** — " + festivalName + " (" + drinkName(featured) + " +" + amount(bonus) + " coins per sale)\n\n" +
			goldenLine(height) + " " + specialLine(height) + "\n\n" +
			"Call `Register(name, gender)` to open your tavern with **180 coins**, 6 mugs of ale, " +
			"starter ingredients, and two thirsty miners. Your chosen name is what the " +
			"rankings show (gender: 0 unspecified, 1 female, 2 male). View your tavern at " +
			"`tavern/<your-address>`.\n\n" +
			leaderboardMarkdown(leaders, "Seasonal leaderboard (top 100)") +
			"\n\n---\n\nSupport / 문의: 81kkll9@gmail.com (bug reports and inquiries welcome)"
	}

	key := strings.TrimPrefix(path, "tavern/")
	t := lookup(key)
	if t == nil {
		shown := escapeMarkdown(key)
		if !validAddressKey(key) {
			shown = "(invalid address)"
		}
		return "# Pocha Tycoon: God of Drinking Games\n\nNo tavern exists for `" + shown + "`.\n\n" +
			"Call `Register(name, gender)` to create yours with **180 coins**, **6 ale**, " +
			"**12 barley**, **12 hops**, **4 honey**, and **4 berries**.\n\n" +
			leaderboardMarkdown(leaders, "Seasonal leaderboard (top 100)")
	}
	return tavernMarkdown(t, height)
}
