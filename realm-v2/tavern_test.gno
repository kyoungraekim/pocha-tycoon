package tavern

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/testutils/v0"
)

// H0 is day 10, season 1 (Berry Bard Jubilee: berry wine +2).
const H0 int64 = 864000

func resetTests() {
	taverns = avl.Tree{}
	leaders = nil
	prevLeaders = nil
	globalSeason = 0
	seasonInit = false
	entropyAcc = 0x9e3779b97f4a7c15
	entropyCalls = 0
	checkpointEpoch = 0
	checkpointInit = false
	checkpoints = [64]checkpointRec{}
	testing.SetHeight(H0)
}

const testSecret = "test-secret-1234"

var testCommit = CommitOf(testSecret)

// recordCheckpoint records the entropy checkpoint for an epoch by
// mixing one call at the epoch's first block (tests share the package,
// so they may call mixEntropy directly).
func recordCheckpoint(epoch int64) {
	testing.SetHeight(epoch * checkpointSpan)
	mixEntropy(testutils.TestAddress("entropy"), epoch*checkpointSpan)
}

// serveCenterForTest pre-records the checkpoint that will score a
// round submitted at submitHeight and returns the scored center.
func serveCenterForTest(cur realm, v *Tavern, submitHeight int64) int {
	recordCheckpoint(targetEpochFor(submitHeight))
	seed := gameSeed("GTK/BOUNCE/JITTER/V2", testSecret, targetEpochFor(submitHeight), v.Owner.String(), v.Round.Nonce)
	center := baseCenter(cur, v, v.Round, submitHeight) + int(seed%13) - 6
	if center < 0 {
		center = 0
	}
	if center > 100 {
		center = 100
	}
	testing.SetHeight(submitHeight)
	return center
}

// submitAndSettleServe commits timing at the current height, records
// the scoring checkpoint, and settles.
func submitAndSettleServe(cur realm, v *Tavern, nonce uint64, timing int) string {
	SubmitServeTiming(cur, nonce, timing)
	recordCheckpoint(v.Round.TargetEpoch)
	return SettleServe(cur, testSecret)
}

func asUser(name string) address {
	addr := testutils.TestAddress(name)
	testing.SetRealm(testing.NewUserRealm(addr))
	return addr
}

func registerAs(cur realm, name string) *Tavern {
	addr := asUser(name)
	// Cross after SetRealm so cur.Previous() is the user realm.
	Register(cross(cur), name, 0)
	return lookup(addr.String())
}

func expectPanic(t *testing.T, label string, f func()) {
	t.Helper()
	if r := revive(f); r == nil {
		t.Errorf("%s: expected panic", label)
	}
}

func eq64(t *testing.T, label string, got, want int64) {
	t.Helper()
	if got != want {
		t.Errorf("%s: got %d, want %d", label, got, want)
	}
}

func eqInt(t *testing.T, label string, got, want int) {
	t.Helper()
	if got != want {
		t.Errorf("%s: got %d, want %d", label, got, want)
	}
}

func eqStr(t *testing.T, label, got, want string) {
	t.Helper()
	if got != want {
		t.Errorf("%s: got %q, want %q", label, got, want)
	}
}

// addCustomer crafts a waiting customer arriving at the current height.
func addCustomer(v *Tavern, ctype int, height int64) uint64 {
	v.CustomerSeq++
	v.Customers = append(v.Customers, Customer{Seq: v.CustomerSeq, Type: ctype, Arrival: height})
	return v.CustomerSeq
}

// addVIP crafts a VIP customer wanting the given drink.
func addVIP(v *Tavern, ctype int, want int, height int64) uint64 {
	seq := addCustomer(v, ctype, height)
	v.Customers[len(v.Customers)-1].VIP = true
	v.Customers[len(v.Customers)-1].WantDrink = want
	return seq
}

// serveAt opens a round for a crafted customer at height h and resolves it
// at h+1 with the given distance from the target center. Returns the grade.
func serveAt(cur realm, v *Tavern, ctype int, drink string, h int64, offset int) string {
	testing.SetHeight(h)
	seq := addCustomer(v, ctype, h)
	nonce := OpenServe(cur, int(seq), drink, testCommit)
	center := serveCenterForTest(cur, v, h+1)
	timing := center + offset
	if timing > 100 {
		timing = center - offset
	}
	if timing < 0 {
		timing = center - offset
	}
	return submitAndSettleServe(cur, v, nonce, timing)
}

func noTutorial(v *Tavern) {
	v.TutorialFlags = 7
	v.TutorialDone = true
}

func TestRegisterDefaults(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("register")))
	v := registerAs(cur, "register")
	if v == nil {
		t.Fatal("registration did not create a tavern")
	}
	eq64(t, "coins", v.Coins, 180)
	eqInt(t, "ale", v.Ale, 6)
	eqInt(t, "barley", v.Barley, 12)
	eqInt(t, "hops", v.Hops, 12)
	eqInt(t, "honey", v.Honey, 4)
	eqInt(t, "berries", v.Berries, 4)
	eqInt(t, "tables level", v.TablesLevel, 1)
	eqInt(t, "brewery level", v.BreweryLevel, 1)
	eqInt(t, "reputation level", v.ReputationLevel, 1)
	eqInt(t, "initial customers", len(v.Customers), 2)
	if v.Customers[0].Type != custMiner || v.Customers[1].Type != custMiner {
		t.Error("initial customers should be miners")
	}
	eq64(t, "next arrival", v.NextArrival, H0+12)
	if len(leaders) != 1 {
		t.Errorf("leaders: got %d, want 1", len(leaders))
	}
}

func TestRegisterTwicePanics(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("duplicate")))
	v := registerAs(cur, "duplicate")
	v.Coins = 123
	expectPanic(t, "double registration", func() { Register(cross(cur), "dup", 0) })
	eq64(t, "coins unchanged", v.Coins, 123)
}

func TestBuyIngredients(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("ingredients")))
	v := registerAs(cur, "ingredients")

	BuyIngredients(cross(cur), "barley", 10)
	eq64(t, "coins after barley", v.Coins, 160)
	eqInt(t, "barley", v.Barley, 22)

	BuyIngredients(cross(cur), "hops", 7)
	eq64(t, "coins after hops", v.Coins, 146)
	eqInt(t, "hops", v.Hops, 19)

	BuyIngredients(cross(cur), "honey", 5)
	eq64(t, "coins after honey", v.Coins, 126)
	eqInt(t, "honey", v.Honey, 9)

	BuyIngredients(cross(cur), "berries", 5)
	eq64(t, "coins after berries", v.Coins, 111)
	eqInt(t, "berries", v.Berries, 9)
	eq64(t, "purchases earn no lifetime", v.Lifetime, 0)
}

func TestBuyValidation(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("badbuy")))
	v := registerAs(cur, "badbuy")
	for _, q := range []int{-1, 0, 1001} {
		expectPanic(t, "bad quantity", func() { BuyIngredients(cross(cur), "barley", q) })
	}
	expectPanic(t, "unknown ingredient", func() { BuyIngredients(cross(cur), "grain", 1) })
	v.Coins = 1
	expectPanic(t, "insufficient coins", func() { BuyIngredients(cross(cur), "barley", 1) })
	eq64(t, "coins unchanged", v.Coins, 1)
	eqInt(t, "barley unchanged", v.Barley, 12)
}

func TestBrewAleBoundary(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("brew")))
	v := registerAs(cur, "brew")

	StartBrew(cross(cur), "ale")
	eqInt(t, "jobs", len(v.Jobs), 1)
	eq64(t, "ready height", v.Jobs[0].Ready, H0+30)
	eqInt(t, "barley consumed", v.Barley, 10)
	eqInt(t, "hops consumed", v.Hops, 10)

	testing.SetHeight(H0 + 29)
	expectPanic(t, "not ready", func() { CollectBrews(cross(cur)) })
	eqInt(t, "job preserved", len(v.Jobs), 1)

	testing.SetHeight(H0 + 30)
	CollectBrews(cross(cur))
	eqInt(t, "ale after collect (6 start + 3 batch)", v.Ale, 9)
	eqInt(t, "jobs cleared", len(v.Jobs), 0)

	expectPanic(t, "double collect", func() { CollectBrews(cross(cur)) })
}

func TestBrewUnlocksAndScaling(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("unlock")))
	v := registerAs(cur, "unlock")

	expectPanic(t, "mead locked at brewery 1", func() { StartBrew(cross(cur), "mead") })
	expectPanic(t, "berry locked at brewery 1", func() { StartBrew(cross(cur), "berry") })

	v.BreweryLevel = 2
	StartBrew(cross(cur), "mead")
	eq64(t, "mead ready at L2 (ceil 90*95%)", v.Jobs[0].Ready, H0+86)

	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("scaling")))
	v = registerAs(cur, "scaling")
	v.BreweryLevel = 5
	StartBrew(cross(cur), "ale")
	eq64(t, "ale ready at L5 (30*70%)", v.Jobs[0].Ready, H0+21)

	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("scaling3")))
	v = registerAs(cur, "scaling3")
	v.BreweryLevel = 3
	StartBrew(cross(cur), "berry")
	eq64(t, "berry ready at L3 (180*90%)", v.Jobs[0].Ready, H0+162)
}

func TestBrewSlots(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("slots")))
	v := registerAs(cur, "slots")
	v.BreweryLevel = 2
	StartBrew(cross(cur), "ale")
	StartBrew(cross(cur), "ale")
	eqInt(t, "jobs at capacity", len(v.Jobs), 2)
	barley := v.Barley
	expectPanic(t, "slots full", func() { StartBrew(cross(cur), "ale") })
	eqInt(t, "barley unchanged", v.Barley, barley)
}

func TestServePerfectMatched(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("perfect")))
	v := registerAs(cur, "perfect")
	noTutorial(v)

	before := v.Coins
	grade := serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eqStr(t, "grade", grade, "perfect")
	// payout = 6 price + 0 rep + 6 tip + 1 miner bonus + 0 festival = 13
	eq64(t, "coin gain", v.Coins-before, 13)
	eq64(t, "lifetime gain", v.Lifetime, 13)
	eq64(t, "lifetime sales", v.LifetimeSales, 1)
	eqInt(t, "combo", v.Combo, 1)
	eq64(t, "score (5+2 matched+2 perfect)", v.Score, 9)
	eqInt(t, "ale consumed", v.Ale, 5)
}

func TestServeBands(cur realm, t *testing.T) {
	cases := []struct {
		offset int
		grade  string
		payout int64 // traveler + ale: 6 + tip + 1 matched bonus
	}{
		{3, "perfect", 13},
		{4, "great", 11},
		{8, "great", 11},
		{9, "good", 9},
		{15, "good", 9},
		{16, "scrape", 7},
		{25, "scrape", 7},
		{26, "spill", 0},
	}
	for _, tc := range cases {
		resetTests()
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("band"+strconv.Itoa(tc.offset))))
		v := registerAs(cur, "band"+strconv.Itoa(tc.offset))
		noTutorial(v)
		v.Combo = 5
		v.HasSuccess = true
		v.LastSuccessHeight = H0
		before := v.Coins
		grade := serveAt(cross(cur), v, custTraveler, "ale", H0, tc.offset)
		eqStr(t, "grade offset "+strconv.Itoa(tc.offset), grade, tc.grade)
		wantCombo := 6
		if tc.grade == "scrape" || tc.grade == "spill" {
			wantCombo = 0
		}
		// Combo 6 => multiplier 150 for good-or-better bands.
		want := tc.payout
		if tc.grade == "perfect" {
			want = 6 + 9 + 1 // tip floor(6*150/100)=9
		} else if tc.grade == "great" {
			want = 6 + 6 + 1 // tip floor(4*150/100)=6
		} else if tc.grade == "good" {
			want = 6 + 3 + 1 // tip floor(2*150/100)=3
		}
		eq64(t, "payout offset "+strconv.Itoa(tc.offset), v.Coins-before, want)
		eqInt(t, "combo offset "+strconv.Itoa(tc.offset), v.Combo, wantCombo)
		eqInt(t, "drink consumed", v.Ale, 5)
	}
}

func TestComboMultipliers(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("combo")))
	v := registerAs(cur, "combo")
	noTutorial(v)
	v.Ale = 50

	// Streak 2 -> 3 crosses into x1.25: perfect tip = floor(6*125/100)=7.
	v.Combo = 2
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	before := v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0, 0)
	eqInt(t, "combo 3", v.Combo, 3)
	eq64(t, "payout at x1.25", v.Coins-before, 6+7+1)

	// Streak 9 -> 10 crosses into x2.00: perfect tip = 12, and reaching
	// combo 10 pays the 40-coin combo milestone.
	v.Combo = 9
	v.LastSuccessHeight = H0 + 2
	before = v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0+2, 0)
	eqInt(t, "combo 10", v.Combo, 10)
	eq64(t, "payout at x2.00 + milestone 40", v.Coins-before, 6+12+1+40)
}

func TestComboIdleReset(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("idle")))
	v := registerAs(cur, "idle")
	noTutorial(v)
	v.Ale = 50

	serveAt(cross(cur), v, custTraveler, "ale", H0, 0)
	eqInt(t, "combo after first", v.Combo, 1)
	// First settle lands at the H0+16 checkpoint; the next round opens
	// 62 blocks later, past the 60-block idle window.
	serveAt(cross(cur), v, custTraveler, "ale", H0+78, 0)
	eqInt(t, "combo reset by idle gap", v.Combo, 1)
}

func TestRoundExpiry(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("expiry")))
	v := registerAs(cur, "expiry")
	noTutorial(v)
	v.Combo = 4
	v.HasSuccess = true
	v.LastSuccessHeight = H0

	seq := addCustomer(v, custTraveler, H0)
	OpenServe(cross(cur), int(seq), "ale", testCommit)
	eqInt(t, "mug consumed at open", v.Ale, 5)

	testing.SetHeight(H0 + 9)
	grade := SettleServe(cross(cur), testSecret)
	eqStr(t, "expired grade", grade, "expired")
	if v.Round != nil {
		t.Error("round should be cleared")
	}
	eqInt(t, "combo reset", v.Combo, 0)
	for _, c := range v.Customers {
		if c.Seq == seq {
			t.Error("expired customer should leave")
		}
	}
	expectPanic(t, "settle after expiry", func() { SettleServe(cross(cur), testSecret) })
}

func TestResolveGuards(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("guards")))
	v := registerAs(cur, "guards")
	seq := addCustomer(v, custTraveler, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale", testCommit)

	expectPanic(t, "submit same block", func() { SubmitServeTiming(cross(cur), nonce, 50) })
	testing.SetHeight(H0 + 1)
	expectPanic(t, "wrong nonce", func() { SubmitServeTiming(cross(cur), nonce+1, 50) })
	expectPanic(t, "timing out of range", func() { SubmitServeTiming(cross(cur), nonce, 101) })
	expectPanic(t, "second open while active", func() {
		seq2 := addCustomer(v, custTraveler, H0+1)
		OpenServe(cross(cur), int(seq2), "ale", testCommit)
	})

	center := serveCenterForTest(cross(cur), v, H0+1)
	submitAndSettleServe(cross(cur), v, nonce, center)
	expectPanic(t, "replay settled round", func() { SubmitServeTiming(cross(cur), nonce, center) })
}

func TestOpenInterval(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("interval")))
	v := registerAs(cur, "interval")
	noTutorial(v)
	v.Ale = 50

	serveAt(cross(cur), v, custTraveler, "ale", H0, 0) // opens H0, resolves H0+1
	testing.SetHeight(H0 + 1)
	expectPanic(t, "open too soon", func() {
		seq := addCustomer(v, custTraveler, H0+1)
		OpenServe(cross(cur), int(seq), "ale", testCommit)
	})
	testing.SetHeight(H0 + 2)
	seq := addCustomer(v, custTraveler, H0+2)
	OpenServe(cross(cur), int(seq), "ale", testCommit)
	if v.Round == nil {
		t.Error("open at +2 blocks should succeed")
	}
}

func TestCustomerArrivalsAndExpiry(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("arrivals")))
	v := registerAs(cur, "arrivals")

	testing.SetHeight(H0 + 61)
	BuyIngredients(cross(cur), "barley", 1) // triggers sync
	// Miners (patience 60) expired; arrivals at +12,+24,+36,+48 fill cap 4.
	eqInt(t, "customers after sync", len(v.Customers), 4)
	eq64(t, "next arrival", v.NextArrival, H0+72)

	// Long absence: only the latest 120 blocks simulate.
	testing.SetHeight(H0 + 100000)
	BuyIngredients(cross(cur), "barley", 1)
	if len(v.Customers) > tableCapacity(v.TablesLevel) {
		t.Errorf("customers exceed capacity: %d", len(v.Customers))
	}
	if v.NextArrival <= H0+100000-120 {
		t.Errorf("lookback not applied: nextArrival %d", v.NextArrival)
	}
}

func TestPreferenceAndFestivalBonus(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("festival")))
	v := registerAs(cur, "festival")
	noTutorial(v)
	v.BreweryLevel = 3
	v.Berry = 5

	before := v.Coins
	grade := serveAt(cross(cur), v, custBard, "berry", H0, 0)
	eqStr(t, "grade", grade, "perfect")
	// 18 price + 0 rep + 6 tip + 3 bard bonus + 2 festival (season 1) = 29
	eq64(t, "payout", v.Coins-before, 29)
	eqInt(t, "season featured sales", v.SeasonFeatured, 1)
	eqInt(t, "season matched sales", v.SeasonMatched, 1)
}

func TestUpgrades(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("upgrades")))
	v := registerAs(cur, "upgrades")
	noTutorial(v)
	v.Coins = 100000

	Upgrade(cross(cur), "tables")
	eq64(t, "coins after tables L2", v.Coins, 100000-90)
	eqInt(t, "tables level", v.TablesLevel, 2)
	eq64(t, "next arrival reset", v.NextArrival, H0+11)

	Upgrade(cross(cur), "brewery")
	eq64(t, "coins after brewery L2", v.Coins, 100000-90-140)
	eqInt(t, "brewery level", v.BreweryLevel, 2)

	expectPanic(t, "reputation needs 15 sales", func() { Upgrade(cross(cur), "reputation") })
	v.LifetimeSales = 15
	Upgrade(cross(cur), "reputation")
	eq64(t, "coins after reputation L2", v.Coins, 100000-90-140-120)
	eq64(t, "reputation bonus L2", reputationBonus(v.ReputationLevel), 1)

	v.TablesLevel, v.BreweryLevel, v.ReputationLevel = 5, 5, 5
	for _, kind := range []string{"tables", "brewery", "reputation"} {
		expectPanic(t, "max "+kind, func() { Upgrade(cross(cur), kind) })
	}
}

func TestTutorialGrants(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("tutorial")))
	v := registerAs(cur, "tutorial")

	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "coins after first sale (+13 payout +10 tutorial)", v.Coins, 203)

	testing.SetHeight(H0 + 2)
	StartBrew(cross(cur), "ale")
	testing.SetHeight(H0 + 32)
	CollectBrews(cross(cur))
	eq64(t, "coins after first collect (+15)", v.Coins, 218)

	Upgrade(cross(cur), "tables")
	eq64(t, "coins after first upgrade (-90 +20 +20 completion)", v.Coins, 168)
	if !v.TutorialDone {
		t.Error("tutorial should be complete")
	}
}

func TestDailyQuests(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("quests")))
	v := registerAs(cur, "quests")
	noTutorial(v)
	v.Ale = 100
	v.BreweryLevel = 3
	v.Daily.QuestIdx = [3]int{0, 0, 0} // 8 sales / 3 collects / 5 good+

	expectPanic(t, "claim before complete", func() { ClaimDailyQuest(cross(cur), 0) })

	h := H0
	for i := 0; i < 8; i++ {
		serveAt(cross(cur), v, custTraveler, "ale", h, 0)
		h += 2
	}
	eqInt(t, "daily sales", v.Daily.Sales, 8)
	eqInt(t, "daily good+", v.Daily.GoodPlus, 8)

	before := v.Coins
	ClaimDailyQuest(cross(cur), 0)
	eq64(t, "hospitality reward", v.Coins, before+20)
	expectPanic(t, "double claim", func() { ClaimDailyQuest(cross(cur), 0) })

	testing.SetHeight(h)
	StartBrew(cross(cur), "ale")
	StartBrew(cross(cur), "ale")
	StartBrew(cross(cur), "ale")
	testing.SetHeight(h + 27) // L3: ceil(30*90/100)=27
	CollectBrews(cross(cur))
	eqInt(t, "collect batches", v.Daily.CollectBatches, 3)

	before = v.Coins
	ClaimDailyQuest(cross(cur), 1)
	eq64(t, "craft reward", v.Coins, before+20)
	ClaimDailyQuest(cross(cur), 2)
	eq64(t, "bounce reward", v.Coins, before+40)

	scoreBefore := v.Score
	before = v.Coins
	ClaimDailyCompletion(cross(cur))
	eq64(t, "completion coins", v.Coins, before+25)
	eq64(t, "completion score", v.Score, scoreBefore+40)
	expectPanic(t, "double completion", func() { ClaimDailyCompletion(cross(cur)) })
}

func TestFestivalMilestones(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("milestones")))
	v := registerAs(cur, "milestones")
	noTutorial(v)

	expectPanic(t, "milestone incomplete", func() { ClaimFestivalMilestone(cross(cur), 0) })
	v.SeasonSales = 40
	before := v.Coins
	ClaimFestivalMilestone(cross(cur), 0)
	eq64(t, "host reward", v.Coins, before+80)
	expectPanic(t, "double milestone", func() { ClaimFestivalMilestone(cross(cur), 0) })

	v.SeasonFeatured = 30
	ClaimFestivalMilestone(cross(cur), 1)
	eq64(t, "specialty reward", v.Coins, before+200)

	v.SeasonMatched = 75
	ClaimFestivalMilestone(cross(cur), 2)
	eq64(t, "beloved reward", v.Coins, before+300)
	if v.CosmeticFlags == 0 {
		t.Error("cosmetic should unlock")
	}
}

func TestRescue(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("rescue")))
	v := registerAs(cur, "rescue")

	expectPanic(t, "rescue with coins", func() { ClaimRescue(cross(cur)) })
	v.Coins = 5
	expectPanic(t, "rescue with drinks", func() { ClaimRescue(cross(cur)) })
	v.Ale = 0
	expectPanic(t, "rescue can still brew", func() { ClaimRescue(cross(cur)) })
	v.Barley, v.Hops, v.Honey, v.Berries = 0, 0, 0, 0
	ClaimRescue(cross(cur))
	eq64(t, "rescue grant", v.Coins, 13)
	expectPanic(t, "double rescue", func() { ClaimRescue(cross(cur)) })
}

func TestLeaderboardOrdering(cur realm, t *testing.T) {
	resetTests()
	var vs []*Tavern
	for i := 0; i < 5; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("leader"+strconv.Itoa(i))))
		vs = append(vs, registerAs(cur, "leader"+strconv.Itoa(i)))
	}
	// Scores: p0=50 (height 100), p1=50 (height 90, earlier wins), p2=80,
	// p3=50 matched 3 (wins tie on matched), p4=10.
	vs[0].Score, vs[0].ScoreHeight = 50, 100
	vs[1].Score, vs[1].ScoreHeight = 50, 90
	vs[2].Score, vs[2].ScoreHeight = 80, 200
	vs[3].Score, vs[3].ScoreHeight, vs[3].ScoreMatched = 50, 300, 3
	vs[4].Score, vs[4].ScoreHeight = 10, 50
	for _, v := range vs {
		updateLeaderboard(v)
	}
	want := []string{vs[2].Owner.String(), vs[3].Owner.String(), vs[1].Owner.String(), vs[0].Owner.String(), vs[4].Owner.String()}
	eqInt(t, "leaderboard size", len(leaders), 5)
	for i, w := range want {
		if leaders[i].Addr != w {
			t.Errorf("leaders[%d]: got %s, want %s", i, leaders[i].Addr, w)
		}
	}
}

func TestSeasonRollover(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("season")))
	v := registerAs(cur, "season")
	noTutorial(v)
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	if v.Score == 0 {
		t.Fatal("expected seasonal score")
	}

	testing.SetHeight(1209600) // season 2
	BuyIngredients(cross(cur), "barley", 1)
	eq64(t, "score reset", v.Score, 0)
	eq64(t, "season id", v.SeasonID, 2)
	if len(prevLeaders) == 0 {
		t.Error("previous season snapshot missing")
	}
}

func TestScoreDailyCap(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("cap")))
	v := registerAs(cur, "cap")
	noTutorial(v)
	v.Daily.ScoreSales = 100
	before := v.Score
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "score capped after 100 sales", v.Score, before)
	eq64(t, "sale still pays", v.LifetimeSales, 1)
}

func TestUnregisteredPanics(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("nobody")))
	expectPanic(t, "buy", func() { BuyIngredients(cross(cur), "barley", 1) })
	expectPanic(t, "brew", func() { StartBrew(cross(cur), "ale") })
	expectPanic(t, "collect", func() { CollectBrews(cross(cur)) })
	expectPanic(t, "open", func() { OpenServe(cross(cur), 1, "ale", testCommit) })
	expectPanic(t, "resolve", func() { SubmitServeTiming(cross(cur), 1, 50) })
	expectPanic(t, "upgrade", func() { Upgrade(cross(cur), "tables") })
	expectPanic(t, "quest", func() { ClaimDailyQuest(cross(cur), 0) })
	expectPanic(t, "rescue", func() { ClaimRescue(cross(cur)) })
}

func TestSeasonBoundaryGuard(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("boundary")))
	v := registerAs(cur, "boundary")
	// Season 2 starts at 1209600; opening at 1209595 leaves only 5 blocks.
	testing.SetHeight(1209595)
	seq := addCustomer(v, custTraveler, 1209595)
	expectPanic(t, "open in final 8 blocks", func() {
		OpenServe(cross(cur), int(seq), "ale", testCommit)
	})
	testing.SetHeight(1209600)
	seq = addCustomer(v, custTraveler, 1209600)
	OpenServe(cross(cur), int(seq), "ale", testCommit)
	if v.Round == nil {
		t.Error("open should succeed in new season")
	}
}

func TestRender(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("render")))
	v := registerAs(cur, "render")
	home := Render("")
	if len(home) == 0 || home[:1] != "#" {
		t.Error("home render empty")
	}
	page := Render("tavern/" + v.Owner.String())
	for _, want := range []string{"Coins", "Waiting customers", "Daily quests", "180", "Golden Hour", "Today's Special", "Best combo", "CHUG DUEL", "Pip the Quick", "Games corner", "Attendance gacha", "Gnome Dice", "High-Low Cards", "Party games", "취기", "31 Game", "고수"} {
		found := false
		for i := 0; i+len(want) <= len(page); i++ {
			if page[i:i+len(want)] == want {
				found = true
				break
			}
		}
		if !found {
			t.Errorf("tavern render missing %q", want)
		}
	}
	lb := Render("leaderboard")
	if len(lb) == 0 {
		t.Error("leaderboard render empty")
	}
	missing := Render("tavern/g1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq")
	if len(missing) == 0 {
		t.Error("missing tavern render empty")
	}
}

// ---- Fun systems ----

func TestGoldenHour(cur realm, t *testing.T) {
	// Window: height%1800 in [900,1080). H0%1800 == 0.
	if goldenAt(H0 + 899) {
		t.Error("H0+899 should not be golden")
	}
	if !goldenAt(H0 + 900) {
		t.Error("H0+900 should be golden")
	}
	if !goldenAt(H0 + 1079) {
		t.Error("H0+1079 should be golden")
	}
	if goldenAt(H0 + 1080) {
		t.Error("H0+1080 should not be golden")
	}
	active, left := goldenStatus(H0 + 900)
	if !active || left != 180 {
		t.Errorf("goldenStatus at start: active=%v left=%d, want true/180", active, left)
	}
	active, left = goldenStatus(H0)
	if active || left != 900 {
		t.Errorf("goldenStatus at H0: active=%v left=%d, want false/900", active, left)
	}

	// Perfect miner+ale payout is 13 normally, 19 in Golden Hour
	// (tip 6 doubled to 12). Golden is snapshotted at open.
	cases := []struct {
		open int64
		want int64
	}{
		{H0 + 899, 13},  // opens just before, resolves inside: no bonus
		{H0 + 900, 19},  // first golden block
		{H0 + 1079, 19}, // last golden block
		{H0 + 1080, 13}, // window closed
	}
	for _, tc := range cases {
		resetTests()
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("golden"+strconv.FormatInt(tc.open, 10))))
		v := registerAs(cur, "golden"+strconv.FormatInt(tc.open, 10))
		noTutorial(v)
		before := v.Coins
		grade := serveAt(cross(cur), v, custMiner, "ale", tc.open, 0)
		eqStr(t, "grade", grade, "perfect")
		eq64(t, "payout open "+strconv.FormatInt(tc.open, 10), v.Coins-before, tc.want)
	}
}

func TestVIPServe(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("vip")))
	v := registerAs(cur, "vip")
	noTutorial(v)

	// VIP miner wants ale; perfect serve: 3*6 price + 6 tip + 1 bonus = 25,
	// and the combo jumps by 2.
	testing.SetHeight(H0)
	seq := addVIP(v, custMiner, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale", testCommit)
	if !v.Round.VIP {
		t.Error("round should snapshot VIP")
	}
	center := serveCenterForTest(cross(cur), v, H0+1)
	before := v.Coins
	testing.SetHeight(H0 + 1)
	grade := submitAndSettleServe(cross(cur), v, nonce, center)
	eqStr(t, "vip grade", grade, "perfect")
	eq64(t, "vip payout", v.Coins-before, 25)
	eqInt(t, "vip perfect combo +2", v.Combo, 2)
	eqInt(t, "best combo", v.BestCombo, 2)

	// VIP wants mead but gets ale: no match bonus, still 3x price and +2.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("vipmiss")))
	v = registerAs(cur, "vipmiss")
	noTutorial(v)
	testing.SetHeight(H0)
	seq = addVIP(v, custMiner, drinkMead, H0)
	nonce = OpenServe(cross(cur), int(seq), "ale", testCommit)
	if v.Round.Matched {
		t.Error("wrong drink for VIP should not match")
	}
	center = serveCenterForTest(cross(cur), v, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	submitAndSettleServe(cross(cur), v, nonce, center)
	eq64(t, "vip wrong-drink payout (18+6)", v.Coins-before, 24)
	eqInt(t, "combo still +2", v.Combo, 2)
}

func TestVIPpatience(cur realm, t *testing.T) {
	eq64(t, "vip miner patience", patienceOf(Customer{Type: custMiner, VIP: true}), 30)
	eq64(t, "vip beekeeper patience", patienceOf(Customer{Type: custBeekeeper, VIP: true}), 45)
	eq64(t, "regular miner patience", patienceOf(Customer{Type: custMiner}), 60)

	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("vipwait")))
	v := registerAs(cur, "vipwait")
	testing.SetHeight(H0)
	vipSeq := addVIP(v, custMiner, drinkAle, H0)
	regSeq := addCustomer(v, custMiner, H0)
	testing.SetHeight(H0 + 30)
	BuyIngredients(cross(cur), "barley", 1) // triggers sync
	for _, c := range v.Customers {
		if c.Seq == vipSeq {
			t.Error("VIP should have left after 30 blocks")
		}
	}
	found := false
	for _, c := range v.Customers {
		if c.Seq == regSeq {
			found = true
		}
	}
	if !found {
		t.Error("regular miner should still be waiting at +30")
	}
}

func TestVIPRollDeterministic(cur realm, t *testing.T) {
	addr := testutils.TestAddress("viproll").String()
	vips := 0
	for seq := uint64(1); seq <= 1000; seq++ {
		vip1, want1 := rollVIP(addr, seq)
		vip2, want2 := rollVIP(addr, seq)
		if vip1 != vip2 || want1 != want2 {
			t.Fatalf("rollVIP not deterministic at seq %d", seq)
		}
		if vip1 {
			vips++
			if want1 < drinkAle || want1 > drinkBerry {
				t.Errorf("vip want out of range: %d", want1)
			}
		}
	}
	if vips == 0 {
		t.Error("expected some VIPs in 1000 arrival slots at 10%")
	}
}

func TestComboMilestones(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("milestone")))
	v := registerAs(cur, "milestone")
	noTutorial(v)
	v.Ale = 100

	// Combo 4 -> 5: payout 6 + tip floor(6*125/100)=7 + 1 = 14, +15 milestone.
	v.Combo = 4
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	before := v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0, 0)
	eqInt(t, "combo 5", v.Combo, 5)
	eq64(t, "payout + milestone 15", v.Coins-before, 14+15)
	eqInt(t, "best combo 5", v.BestCombo, 5)

	// Combo 5 -> 6: milestone not paid twice in one streak.
	before = v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0+2, 0)
	eqInt(t, "combo 6", v.Combo, 6)
	eq64(t, "payout no second milestone (6+9+1)", v.Coins-before, 16)

	// Spill resets the streak and the milestone mask; best combo survives.
	serveAt(cross(cur), v, custTraveler, "ale", H0+4, 26)
	eqInt(t, "combo reset", v.Combo, 0)
	eqInt(t, "mask reset", v.MilestoneMask, 0)
	eqInt(t, "best combo survives", v.BestCombo, 6)

	// Climb again: milestone 5 pays again in the new streak.
	v.Combo = 4
	v.LastSuccessHeight = H0 + 6
	before = v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0+6, 0)
	eq64(t, "milestone pays again next streak", v.Coins-before, 14+15)

	// Milestone 20: combo 19 -> 20 pays 100.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("milestone20")))
	v = registerAs(cur, "milestone20")
	noTutorial(v)
	v.Ale = 100
	v.Combo = 19
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	before = v.Coins
	serveAt(cross(cur), v, custTraveler, "ale", H0, 0)
	eqInt(t, "combo 20", v.Combo, 20)
	eq64(t, "payout + milestone 100 (6+12+1+100)", v.Coins-before, 119)

	// VIP perfect jumps 4 -> 6 and still collects the combo-5 milestone.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("milestonevip")))
	v = registerAs(cur, "milestonevip")
	noTutorial(v)
	v.Combo = 4
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	testing.SetHeight(H0)
	seq := addVIP(v, custTraveler, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale", testCommit)
	center := serveCenterForTest(cross(cur), v, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	submitAndSettleServe(cross(cur), v, nonce, center)
	eqInt(t, "vip jump combo 6", v.Combo, 6)
	// 18 price + tip floor(6*150/100)=9 + 1 bonus + 15 milestone = 43
	eq64(t, "vip payout + milestone", v.Coins-before, 43)
}

func TestTodaysSpecial(cur realm, t *testing.T) {
	eqInt(t, "day 10 special", specialDrinkForDay(10), drinkMead)
	eqInt(t, "day 11 special", specialDrinkForDay(11), drinkBerry)
	eqInt(t, "day 12 special", specialDrinkForDay(12), drinkAle)
	eq64(t, "ale special bonus", specialBonus(drinkAle), 3)
	eq64(t, "mead special bonus", specialBonus(drinkMead), 6)
	eq64(t, "berry special bonus", specialBonus(drinkBerry), 9)

	// Day 10 (H0): mead is special. Beekeeper + mead perfect:
	// 12 + 6 tip + 2 bonus + 6 special = 26.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("special")))
	v := registerAs(cur, "special")
	noTutorial(v)
	v.BreweryLevel = 2
	v.Mead = 5
	before := v.Coins
	serveAt(cross(cur), v, custBeekeeper, "mead", H0, 0)
	eq64(t, "special mead payout", v.Coins-before, 26)

	// Same day, ale is not special: plain 13.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("specialale")))
	v = registerAs(cur, "specialale")
	noTutorial(v)
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "non-special ale payout", v.Coins-before, 13)

	// Day 11: berry is special (and festival-featured in season 1).
	// Bard + berry perfect: 18 + 6 tip + 3 bonus + 2 festival + 9 special = 38.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("specialberry")))
	v = registerAs(cur, "specialberry")
	noTutorial(v)
	v.BreweryLevel = 3
	v.Berry = 5
	before = v.Coins
	serveAt(cross(cur), v, custBard, "berry", H0+86400, 0)
	eq64(t, "special berry payout", v.Coins-before, 38)
}

func TestBounceNarrowing(cur realm, t *testing.T) {
	type bands struct{ p, g, d, s int }
	cases := []struct {
		combo int
		want  bands
	}{
		{0, bands{3, 8, 15, 25}},
		{10, bands{3, 8, 15, 25}},
		{14, bands{3, 8, 15, 25}},
		{15, bands{2, 6, 12, 21}},
		{20, bands{1, 4, 9, 17}},
		{25, bands{1, 3, 6, 13}},
		{100, bands{1, 3, 6, 13}}, // shrink capped: Perfect floor is 1
	}
	for _, tc := range cases {
		p, g, d, s := bandThresholds(tc.combo)
		if p != tc.want.p || g != tc.want.g || d != tc.want.d || s != tc.want.s {
			t.Errorf("bandThresholds(%d): got %d/%d/%d/%d, want %d/%d/%d/%d",
				tc.combo, p, g, d, s, tc.want.p, tc.want.g, tc.want.d, tc.want.s)
		}
	}

	// At combo 25, distance 2 is Great (not Perfect); distance 1 is Perfect.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("narrow")))
	v := registerAs(cur, "narrow")
	noTutorial(v)
	v.Ale = 100
	v.Combo = 25
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	grade := serveAt(cross(cur), v, custTraveler, "ale", H0, 2)
	eqStr(t, "distance 2 at combo 25", grade, "great")

	v.Combo = 25
	v.LastSuccessHeight = H0 + 2
	grade = serveAt(cross(cur), v, custTraveler, "ale", H0+2, 1)
	eqStr(t, "distance 1 at combo 25", grade, "perfect")
}

// ---- CHUG DUEL ----

func TestDuelWinAndUnlock(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("duelwin")))
	v := registerAs(cur, "duelwin")
	noTutorial(v)

	expectPanic(t, "rival 1 locked", func() { StartDuel(cross(cur), 1) })
	expectPanic(t, "rival out of range", func() { StartDuel(cross(cur), 4) })

	StartDuel(cross(cur), 0)
	if v.Duel == nil {
		t.Fatal("duel should be active")
	}
	expectPanic(t, "second duel while active", func() { StartDuel(cross(cur), 0) })
	expectPanic(t, "commit same block", func() { CommitDuelTaps(cross(cur), testCommit) })
	expectPanic(t, "reveal before commit", func() { RevealDuel(cross(cur), testSecret, 10) })

	// Choose a secret whose seeded rival score is beatable, then commit
	// it: the rival pace (85-130% of base) is unknown at commit time in
	// real play; the test picks a favorable seed to exercise the win
	// path deterministically.
	testing.SetHeight(H0 + 10)
	recordCheckpoint(targetEpochFor(H0 + 10))
	testing.SetHeight(H0 + 10)
	tapCap := duelTapCap(0, 10)
	winSecret := ""
	winTaps := 0
	for i := 0; i < 200 && winSecret == ""; i++ {
		secret := "duel-secret-" + strconv.Itoa(i)
		seed := gameSeed("GTK/DUEL/V2", secret, targetEpochFor(H0+10), v.Owner.String(), v.Duel.Nonce, "0")
		rival := rivalScore(v, v.Duel, 10, seed)
		if rival < tapCap {
			winSecret = secret
			winTaps = rival + 1
		}
	}
	if winSecret == "" {
		t.Fatal("no beatable duel seed found")
	}
	CommitDuelTaps(cross(cur), CommitOf(winSecret))
	before := v.Coins
	scoreBefore := v.Score
	result := RevealDuel(cross(cur), winSecret, winTaps)
	eqStr(t, "duel result", result, "win")
	eq64(t, "prize coins", v.Coins-before, 30)
	eq64(t, "score prize", v.Score-scoreBefore, 10)
	eqInt(t, "wins", v.DuelWins, 1)
	eqInt(t, "highest beaten", v.HighestRivalBeaten, 0)

	// Cooldown blocks an immediate rematch; rival 2 is still locked.
	expectPanic(t, "cooldown", func() { StartDuel(cross(cur), 1) })
	testing.SetHeight(H0 + 10 + 300)
	expectPanic(t, "rival 2 still locked", func() { StartDuel(cross(cur), 2) })
	StartDuel(cross(cur), 1)
	if v.Duel == nil || v.Duel.RivalID != 1 {
		t.Error("rival 1 should be unlocked after beating rival 0")
	}
}

func TestDuelLoseAndCap(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("duellose")))
	v := registerAs(cur, "duellose")
	noTutorial(v)

	expectPanic(t, "reveal without duel", func() { RevealDuel(cross(cur), testSecret, 10) })

	StartDuel(cross(cur), 0)
	// Commit at +2 blocks: the rival-relative cap is 10 taps.
	testing.SetHeight(H0 + 2)
	CommitDuelTaps(cross(cur), testCommit)
	recordCheckpoint(v.Duel.TargetEpoch)
	expectPanic(t, "tap cap", func() { RevealDuel(cross(cur), testSecret, 25) })
	expectPanic(t, "negative taps", func() { RevealDuel(cross(cur), testSecret, -1) })
	expectPanic(t, "wrong secret", func() { RevealDuel(cross(cur), "wrong-secret", 5) })

	// 0 taps loses to any Pip roll: consolation 5 coins.
	before := v.Coins
	result := RevealDuel(cross(cur), testSecret, 0)
	eqStr(t, "duel result", result, "lose")
	eq64(t, "consolation", v.Coins-before, 5)
	eqInt(t, "losses", v.DuelLosses, 1)
	eqInt(t, "highest beaten unchanged", v.HighestRivalBeaten, -1)
}

func TestDuelExpiry(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("duelexpire")))
	v := registerAs(cur, "duelexpire")
	noTutorial(v)

	StartDuel(cross(cur), 0)
	testing.SetHeight(H0 + 13) // window is H+1..H+12
	before := v.Coins
	result := RevealDuel(cross(cur), testSecret, 100)
	eqStr(t, "expired result", result, "expired")
	eq64(t, "no consolation on expiry", v.Coins-before, 0)
	eqInt(t, "losses", v.DuelLosses, 1)
	if v.Duel != nil {
		t.Error("duel should be cleared")
	}
	// Cooldown runs from the expiry height.
	expectPanic(t, "cooldown after expiry", func() { StartDuel(cross(cur), 0) })
	testing.SetHeight(H0 + 13 + 300)
	StartDuel(cross(cur), 0)
	if v.Duel == nil {
		t.Error("duel should restart after cooldown")
	}
}

func TestDuelRivalScoreBounds(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("duelscore")))
	v := registerAs(cur, "duelscore")
	d := &DuelState{RivalID: 3, OpenHeight: H0, Nonce: 1}
	// Grimjaw: base 90 per 10 blocks; seed factor 85-130% puts the
	// score at 76..117 for elapsed 10. The tap cap (103) sits inside
	// that range, so committing the cap cannot guarantee a win.
	maxScore := 0
	for nonce := uint64(1); nonce <= 200; nonce++ {
		d.Nonce = nonce
		seed := mixHash(hash64("GTK/DUEL/V2", "bounds", strconv.FormatUint(nonce, 10)))
		sc := rivalScore(v, d, 10, seed)
		if sc < 76 || sc > 117 {
			t.Errorf("rivalScore nonce %d: got %d, want 76..117", nonce, sc)
		}
		if sc > maxScore {
			maxScore = sc
		}
	}
	eqInt(t, "grimjaw cap at 10 blocks", duelTapCap(3, 10), 103)
	if maxScore <= duelTapCap(3, 10) {
		t.Errorf("rival max %d should exceed cap %d (no guaranteed win)", maxScore, duelTapCap(3, 10))
	}
	eqInt(t, "pip cap at 10 blocks", duelTapCap(0, 10), 51)
	eqInt(t, "pip cap at 1 block", duelTapCap(0, 1), 5)
}

// ---- Side games ----

func TestDiceOutcomeTable(cur realm, t *testing.T) {
	// Rival total includes the +1 house die.
	cases := []struct {
		p1, p2, r1, r2 int
		mult           int
		result         string
	}{
		{6, 5, 3, 3, 2, "win"},     // 11 vs 6+1
		{4, 4, 2, 3, 4, "doubles"}, // 8 vs 5+1
		{6, 6, 5, 5, 4, "doubles"}, // 12 vs 10+1
		{5, 5, 4, 5, 1, "tie"},     // 10 vs 9+1
		{3, 4, 3, 3, 1, "tie"},     // 7 vs 6+1
		{2, 3, 4, 4, 0, "lose"},    // 5 vs 8+1
		{1, 1, 1, 2, 0, "lose"},    // doubles but loses: 2 vs 3+1
	}
	for _, tc := range cases {
		mult, result := diceOutcome(tc.p1, tc.p2, tc.r1, tc.r2)
		if mult != tc.mult || result != tc.result {
			t.Errorf("diceOutcome(%d,%d,%d,%d): got %d/%s, want %d/%s",
				tc.p1, tc.p2, tc.r1, tc.r2, mult, result, tc.mult, tc.result)
		}
	}
}

func TestDiceFlow(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("dice")))
	v := registerAs(cur, "dice")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "bad bet tier", func() { RollDice(cross(cur), 3, testCommit) })
	expectPanic(t, "settle without roll", func() { SettleDice(cross(cur), testSecret) })

	// Play rolls until each outcome class has been seen; every payout
	// and record update is checked against the seed-recomputed outcome.
	seen := map[string]bool{}
	h := H0
	for i := 0; i < 200 && len(seen) < 4; i++ {
		testing.SetHeight(h)
		RollDice(cross(cur), 10, testCommit)
		recordCheckpoint(v.Dice.TargetEpoch)
		seed := gameSeed("GTK/DICE/SEED/V2", testSecret, v.Dice.TargetEpoch, v.Owner.String(), v.Dice.Nonce)
		p1, p2, r1, r2 := diceRolls(seed)
		mult, result := diceOutcome(p1, p2, r1, r2)
		before := v.Coins
		out := SettleDice(cross(cur), testSecret)
		if out == "" {
			t.Fatal("empty dice result")
		}
		eq64(t, "dice payout "+result, v.Coins-before, int64(10*mult))
		seen[result] = true
		h += 2
	}
	for _, want := range []string{"win", "doubles", "tie", "lose"} {
		if !seen[want] {
			t.Errorf("dice outcome %q never seen in 200 rolls", want)
		}
	}
	if v.DiceWins == 0 || v.DiceLosses == 0 || v.DiceTies == 0 {
		t.Errorf("dice record incomplete: W%d L%d T%d", v.DiceWins, v.DiceLosses, v.DiceTies)
	}

	// Wrong secret is rejected; expiry counts as a loss and keeps the bet.
	testing.SetHeight(h)
	RollDice(cross(cur), 5, testCommit)
	recordCheckpoint(v.Dice.TargetEpoch)
	expectPanic(t, "wrong secret", func() { SettleDice(cross(cur), "wrong-secret") })
	losses := v.DiceLosses
	before := v.Coins
	testing.SetHeight(h + revealWindowBlocks + 1)
	result := SettleDice(cross(cur), testSecret)
	eqStr(t, "expired roll", result, "expired")
	eqInt(t, "expiry is a loss", v.DiceLosses, losses+1)
	eq64(t, "bet lost", v.Coins, before)
}

func TestHighLowFlow(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("highlow")))
	v := registerAs(cur, "highlow")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "bad bet tier", func() { StartHighLow(cross(cur), 7, testCommit) })
	expectPanic(t, "guess without game", func() { GuessHighLow(cross(cur), true) })
	expectPanic(t, "cashout without game", func() { CashOutHighLow(cross(cur)) })

	// Pick a secret whose shoe has no ties in the first three draws.
	recordCheckpoint(targetEpochFor(H0))
	goodSecret := ""
	for i := 0; i < 200 && goodSecret == ""; i++ {
		secret := "hl-secret-" + strconv.Itoa(i)
		seed := gameSeed("GTK/HIGHLOW/SEED/V2", secret, targetEpochFor(H0), v.Owner.String(), 1)
		c0, c1, c2, c3 := highLowCard(seed, 0), highLowCard(seed, 1), highLowCard(seed, 2), highLowCard(seed, 3)
		if c1 != c0 && c2 != c1 && c3 != c2 {
			goodSecret = secret
		}
	}
	if goodSecret == "" {
		t.Fatal("no tie-free shoe found")
	}
	testing.SetHeight(H0)
	StartHighLow(cross(cur), 10, CommitOf(goodSecret))
	eq64(t, "bet consumed", v.Coins, 9990)
	expectPanic(t, "second game while active", func() { StartHighLow(cross(cur), 5, testCommit) })
	expectPanic(t, "cashout before any guess", func() { CashOutHighLow(cross(cur)) })
	expectPanic(t, "guess before reveal", func() { GuessHighLow(cross(cur), true) })

	reveal := RevealHighLow(cross(cur), goodSecret)
	if reveal != "card "+strconv.Itoa(v.HighLow.Card) {
		t.Errorf("reveal result %q does not match dealt card", reveal)
	}

	// Guess correctly three times from the fixed shoe.
	for streak := 1; streak <= 3; streak++ {
		next := highLowCard(v.HighLow.Seed, v.HighLow.Streak+1)
		result := GuessHighLow(cross(cur), next > v.HighLow.Card)
		eqStr(t, "guess result", result, "streak "+strconv.Itoa(streak))
		eqInt(t, "card updated", v.HighLow.Card, next)
	}
	before := v.Coins
	CashOutHighLow(cross(cur))
	eq64(t, "cashout at streak 3 pays 2x", v.Coins-before, 20)
	if v.HighLow != nil {
		t.Error("game should end on cashout")
	}

	// Wrong guess loses the pot.
	testing.SetHeight(H0 + 40)
	recordCheckpoint(targetEpochFor(H0 + 40))
	testing.SetHeight(H0 + 40)
	seed2 := gameSeed("GTK/HIGHLOW/SEED/V2", testSecret, targetEpochFor(H0+40), v.Owner.String(), 2)
	StartHighLow(cross(cur), 25, testCommit)
	RevealHighLow(cross(cur), testSecret)
	next := highLowCard(seed2, 1)
	before = v.Coins
	result := GuessHighLow(cross(cur), next < v.HighLow.Card) // wrong direction (tie also loses)
	eqStr(t, "wrong guess", result, "lose")
	eq64(t, "pot lost", v.Coins, before)
	if v.HighLow != nil {
		t.Error("game should end on wrong guess")
	}

	// Tie loses too: pick a secret whose first draw ties the opener.
	testing.SetHeight(H0 + 80)
	recordCheckpoint(targetEpochFor(H0 + 80))
	tieSecret := ""
	for i := 0; i < 500 && tieSecret == ""; i++ {
		secret := "hl-tie-" + strconv.Itoa(i)
		seed := gameSeed("GTK/HIGHLOW/SEED/V2", secret, targetEpochFor(H0+80), v.Owner.String(), 3)
		if highLowCard(seed, 1) == highLowCard(seed, 0) {
			tieSecret = secret
		}
	}
	if tieSecret == "" {
		t.Fatal("no tie shoe found")
	}
	testing.SetHeight(H0 + 80)
	StartHighLow(cross(cur), 5, CommitOf(tieSecret))
	RevealHighLow(cross(cur), tieSecret)
	result = GuessHighLow(cross(cur), true)
	eqStr(t, "tie loses", result, "lose")

	// Insufficient balance.
	v.Coins = 4
	expectPanic(t, "insufficient coins", func() { StartHighLow(cross(cur), 5, testCommit) })
}

func TestHighLowLadder(cur realm, t *testing.T) {
	want := []int64{100, 120, 150, 200, 300, 450, 650, 650}
	for streak, w := range want {
		eq64(t, "ladder streak "+strconv.Itoa(streak), highLowMult100(streak), w)
	}
}

// ---- Party games (AI 포차) ----

func TestBR31OptimalMove(cur realm, t *testing.T) {
	cases := []struct{ count, want int }{
		{0, 2}, {1, 1}, {2, 0}, {3, 3}, {5, 1}, {26, 0}, {27, 3}, {29, 1}, {30, 0},
	}
	for _, tc := range cases {
		if got := br31OptimalMove(tc.count); got != tc.want {
			t.Errorf("br31OptimalMove(%d): got %d, want %d", tc.count, got, tc.want)
		}
	}
	for _, k := range []int{2, 6, 10, 14, 18, 22, 26, 30} {
		if !br31Key(k) {
			t.Errorf("%d should be a key number", k)
		}
	}
	for _, k := range []int{0, 1, 3, 31, 34} {
		if br31Key(k) {
			t.Errorf("%d should not be a key number", k)
		}
	}
}

func TestBR31GosuStrategy(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("br31gosu")))
	v := registerAs(cur, "br31gosu")
	noTutorial(v)

	// 고수 (2% mistake): for each count, find a secret whose seed does
	// not trigger a mistake and verify the AI takes the key move.
	g := &BR31State{RivalID: 0, Nonce: 7, TargetEpoch: targetEpochFor(H0)}
	recordCheckpoint(g.TargetEpoch)
	for _, count := range []int{0, 3, 5, 9, 13, 21, 27, 29} {
		g.Count = count
		found := false
		for i := 0; i < 500; i++ {
			secret := "br31-secret-" + strconv.Itoa(i)
			seed := gameSeed("GTK/BR31/AI/V2", secret, g.TargetEpoch, v.Owner.String(), g.Nonce, number(count))
			if int(seed%100) >= 2 {
				eqInt(t, "gosu move at count "+strconv.Itoa(count), aiBR31Move(v, g, secret), br31OptimalMove(count))
				found = true
				break
			}
		}
		if !found {
			t.Fatalf("no non-mistake secret found for count %d", count)
		}
	}

	// Mistake deviation exists: some secret makes 고수 leave the key move.
	g.Count = 5 // optimal is 1 (to 6)
	deviated := false
	for i := 0; i < 5000; i++ {
		if aiBR31Move(v, g, "br31-secret-"+strconv.Itoa(i)) != 1 {
			deviated = true
			break
		}
	}
	if !deviated {
		t.Error("expected a mistake deviation for 고수 within 5000 secrets")
	}
}

func TestBR31FullGameWin(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("br31win")))
	v := registerAs(cur, "br31win")
	noTutorial(v)
	v.Coins = 1000

	StartBR31(cross(cur), 0, 10, testCommit) // vs 고수
	recordCheckpoint(v.BR31.TargetEpoch)
	eq64(t, "bet consumed", v.Coins, 990)
	expectPanic(t, "count 0", func() { PlayBR31(cross(cur), testSecret, 0) })
	expectPanic(t, "count 4", func() { PlayBR31(cross(cur), testSecret, 4) })
	expectPanic(t, "wrong secret", func() { PlayBR31(cross(cur), "wrong-secret", 2) })

	// Optimal player: always take the next key. Taking 2 first forces
	// the win against any reply, whatever the AI seed rolls.
	before := v.Coins
	scoreBefore := v.Score
	result := ""
	h := H0
	for i := 0; i < 40 && result == ""; i++ {
		h++
		testing.SetHeight(h)
		move := br31OptimalMove(v.BR31.Count)
		if move == 0 {
			move = 1
		}
		r := PlayBR31(cross(cur), testSecret, move)
		if r == "win" || r == "lose" {
			result = r
		}
	}
	eqStr(t, "optimal player beats 고수", result, "win")
	eq64(t, "win pays 2x", v.Coins-before, 20)
	eq64(t, "win score", v.Score-scoreBefore, 30)
	eqInt(t, "party wins", v.PartyWins, 1)
	eqInt(t, "drunk stays 0", v.Drunk, 0)
	if v.BR31 != nil {
		t.Error("game should be cleared")
	}
}

func TestBR31LoseAndRematch(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("br31lose")))
	v := registerAs(cur, "br31lose")
	noTutorial(v)
	v.Coins = 1000

	// Lose to 승부욕 (rival 2) by always saying 3 numbers. Pick a
	// secret whose AI rolls are all optimal at the counts the AI
	// replies from (3,9,13,17,21,25,29), so the AI takes every key.
	h := H0
	recordCheckpoint(targetEpochFor(h))
	loseSecret := ""
	for i := 0; i < 5000 && loseSecret == ""; i++ {
		secret := "br31-lose-" + strconv.Itoa(i)
		ok := true
		for _, c := range []int{3, 9, 13, 17, 21, 25, 29} {
			seed := gameSeed("GTK/BR31/AI/V2", secret, targetEpochFor(h), v.Owner.String(), 1, number(c))
			if int(seed%100) < 10 {
				ok = false
				break
			}
		}
		if ok {
			loseSecret = secret
		}
	}
	if loseSecret == "" {
		t.Fatal("no optimal-AI secret found")
	}
	testing.SetHeight(h)
	StartBR31(cross(cur), 2, 10, CommitOf(loseSecret))
	for i := 0; i < 40 && v.BR31 != nil; i++ {
		h++
		testing.SetHeight(h)
		PlayBR31(cross(cur), loseSecret, 3)
	}
	eqInt(t, "party losses", v.PartyLosses, 1)
	eqInt(t, "drunk +1", v.Drunk, 1)
	eqInt(t, "loss streak", v.PartyLossStreak, 1)

	// Rematch: win with optimal play; 승부욕 pays 2.5x (200 + 50 streak).
	h++
	testing.SetHeight(h)
	StartBR31(cross(cur), 2, 10, testCommit)
	recordCheckpoint(v.BR31.TargetEpoch)
	before := v.Coins
	result := ""
	for i := 0; i < 40 && result == ""; i++ {
		h++
		testing.SetHeight(h)
		move := br31OptimalMove(v.BR31.Count)
		if move == 0 {
			move = 1
		}
		r := PlayBR31(cross(cur), testSecret, move)
		if r == "win" || r == "lose" {
			result = r
		}
	}
	eqStr(t, "rematch result", result, "win")
	eq64(t, "rematch bonus payout 2.5x", v.Coins-before, 25)
	eqInt(t, "drunk back to 0", v.Drunk, 0)
	eqInt(t, "streak cleared", v.PartyLossStreak, 0)
}

func TestUpDown(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("updown")))
	v := registerAs(cur, "updown")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "guess without game", func() { GuessUpDown(cross(cur), testSecret, 25) })
	StartUpDown(cross(cur), 10, testCommit)
	// The target is not computable before the entropy checkpoint
	// exists: guessing now panics on the missing checkpoint.
	expectPanic(t, "guess before checkpoint", func() { GuessUpDown(cross(cur), testSecret, 25) })
	recordCheckpoint(v.UpDown.TargetEpoch)
	target := upDownTarget(v, v.UpDown, testSecret)
	if target < 1 || target > 50 {
		t.Fatalf("target out of range: %d", target)
	}
	expectPanic(t, "guess out of range", func() { GuessUpDown(cross(cur), testSecret, 51) })
	expectPanic(t, "wrong secret", func() { GuessUpDown(cross(cur), "wrong-secret", 25) })
	expectPanic(t, "second party game", func() { StartBR31(cross(cur), 0, 5, testCommit) })

	// Direction feedback, then correct on guess 2 -> 5x.
	wrong := target - 1
	if wrong < 1 {
		wrong = target + 1
	}
	wantDir := "up"
	if wrong > target {
		wantDir = "down"
	}
	eqStr(t, "direction", GuessUpDown(cross(cur), testSecret, wrong), wantDir)
	before := v.Coins
	eqStr(t, "correct", GuessUpDown(cross(cur), testSecret, target), "correct")
	eq64(t, "5x payout", v.Coins-before, 50)
	eqInt(t, "party wins", v.PartyWins, 1)

	// Reward tiers: correct on guess 5 -> 3x; guess 7 -> 2x; guess 8 -> 1x.
	tiers := []struct {
		guesses int
		mult    int64
	}{{5, 3}, {7, 2}, {8, 1}}
	for _, tc := range tiers {
		StartUpDown(cross(cur), 10, testCommit)
		recordCheckpoint(v.UpDown.TargetEpoch)
		target = upDownTarget(v, v.UpDown, testSecret)
		wrong = target - 1
		if wrong < 1 {
			wrong = target + 1
		}
		for g := 1; g < tc.guesses; g++ {
			GuessUpDown(cross(cur), testSecret, wrong)
		}
		before = v.Coins
		GuessUpDown(cross(cur), testSecret, target)
		eq64(t, "tier payout guesses "+strconv.Itoa(tc.guesses), v.Coins-before, 10*tc.mult)
	}

	// Eight wrong guesses lose and add 취기.
	StartUpDown(cross(cur), 10, testCommit)
	recordCheckpoint(v.UpDown.TargetEpoch)
	target = upDownTarget(v, v.UpDown, testSecret)
	wrong = target - 1
	if wrong < 1 {
		wrong = target + 1
	}
	drunkBefore := v.Drunk
	result := ""
	for g := 0; g < 8; g++ {
		result = GuessUpDown(cross(cur), testSecret, wrong)
	}
	eqStr(t, "out of guesses", result, "lose")
	eqInt(t, "drunk +1 on loss", v.Drunk, drunkBefore+1)
	if v.UpDown != nil {
		t.Error("game should end after 8 guesses")
	}
}

func Test369Claps(cur realm, t *testing.T) {
	cases := map[int]int{
		1: 0, 3: 1, 6: 1, 9: 1, 10: 0, 13: 1, 23: 1, 30: 1,
		33: 2, 36: 2, 39: 2, 63: 2, 66: 2, 69: 2, 93: 2, 96: 2, 99: 2,
		100: 0, 42: 0,
	}
	for n, want := range cases {
		eqInt(t, "clapCount "+strconv.Itoa(n), clapCount(n), want)
	}
}

func Test369Flow(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("g369")))
	v := registerAs(cur, "g369")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "play without game", func() { Play369(cross(cur), testSecret, 0) })
	Start369(cross(cur), 10, testCommit)
	eqInt(t, "first number", v.G369.Number, 1)
	eqInt(t, "first rival rotates to 고수", v.G369.RivalID, 0)
	expectPanic(t, "claps out of range", func() { Play369(cross(cur), testSecret, 3) })
	expectPanic(t, "second party game", func() { StartUpDown(cross(cur), 5, testCommit) })

	// Wrong clap on 1 (needs 0) ends the match.
	eqStr(t, "wrong clap loses", Play369(cross(cur), testSecret, 1), "lose")
	eqInt(t, "drunk +1", v.Drunk, 1)
	eqInt(t, "party losses", v.PartyLosses, 1)

	// Correct play advances by 2 while the AI survives; an AI fumble
	// ends the match with a win. Pick a secret whose AI survives its
	// first number (2) against rival 1 (25% mistake rate).
	testing.SetHeight(H0 + 40)
	recordCheckpoint(targetEpochFor(H0 + 40))
	goodSecret := ""
	for i := 0; i < 500 && goodSecret == ""; i++ {
		secret := "g369-secret-" + strconv.Itoa(i)
		seed := gameSeed("GTK/369/AI/V2", secret, targetEpochFor(H0+40), v.Owner.String(), 2, "2")
		if int(seed%100) >= 25 {
			goodSecret = secret
		}
	}
	if goodSecret == "" {
		t.Fatal("no AI-survives secret found")
	}
	testing.SetHeight(H0 + 40)
	Start369(cross(cur), 10, CommitOf(goodSecret))
	eqInt(t, "second rival rotates", v.G369.RivalID, 1)

	before := v.Coins
	survived := 0
	advanced := false
	for i := 0; i < 60 && v.G369 != nil; i++ {
		num := v.G369.Number
		r := Play369(cross(cur), goodSecret, clapCount(num))
		if r == "number "+strconv.Itoa(num+2) {
			advanced = true
		}
		if r == "win" {
			survived = num + 1
			if num >= 99 {
				survived = 99
			}
		}
	}
	if !advanced {
		t.Error("369 did not advance by 2 on correct play")
	}
	if survived == 0 {
		t.Fatal("369 match did not end in a win")
	}
	wantPayout := int64(10) + 2*int64(survived/10)
	if survived >= 50 {
		wantPayout += 50
	}
	eq64(t, "369 payout", v.Coins-before, wantPayout)

	// Surviving to 99 wins outright with the 50+ bonus.
	Start369(cross(cur), 25, testCommit)
	v.G369.Number = 99
	before = v.Coins
	eqStr(t, "win at 99", Play369(cross(cur), testSecret, 2), "win")
	eq64(t, "99 payout (25 + 18 + 50)", v.Coins-before, 93)
}

func TestDrunkLockout(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("drunk")))
	v := registerAs(cur, "drunk")
	noTutorial(v)
	v.Coins = 10000

	// Four losses -> 취기 4; one win -> 3; two losses -> 5 (lockout).
	lose369 := func() {
		Start369(cross(cur), 5, testCommit)
		Play369(cross(cur), testSecret, 1) // wrong on number 1
	}
	lose369()
	lose369()
	lose369()
	lose369()
	eqInt(t, "drunk 4", v.Drunk, 4)

	Start369(cross(cur), 5, testCommit)
	v.G369.Number = 99
	Play369(cross(cur), testSecret, 2)
	eqInt(t, "win sobers to 3", v.Drunk, 3)

	lose369()
	lose369()
	eqInt(t, "drunk 5", v.Drunk, 5)
	expectPanic(t, "locked at drunk 5", func() { Start369(cross(cur), 5, testCommit) })
	expectPanic(t, "br31 locked too", func() { StartBR31(cross(cur), 0, 5, testCommit) })
	expectPanic(t, "updown locked too", func() { StartUpDown(cross(cur), 5, testCommit) })

	// After 600 blocks of rest, 취기 resets to 2 and games reopen.
	restUntil := v.RestUntil
	testing.SetHeight(restUntil - 1)
	expectPanic(t, "still resting", func() { Start369(cross(cur), 5, testCommit) })
	testing.SetHeight(restUntil)
	Start369(cross(cur), 5, testCommit)
	eqInt(t, "drunk reset to 2 after rest", v.Drunk, 2)
	if v.G369 == nil {
		t.Error("party game should start after rest")
	}
}

// ---- Render projection expiry (bug regression) ----

func TestRenderProjectionExpiry(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("projection")))
	v := registerAs(cur, "projection")

	// Idle well past every patience window without any sync.
	height := H0 + 2000
	testing.SetHeight(height)
	projected := projectedCustomers(v, height)
	if len(projected) == 0 {
		t.Fatal("projection should show fresh arrivals after idle time")
	}
	if len(projected) > tableCapacity(v.TablesLevel) {
		t.Errorf("projection exceeds capacity: %d", len(projected))
	}
	for _, c := range projected {
		if c.Seq <= 2 {
			t.Errorf("departed starter customer %d still projected", c.Seq)
		}
		if !c.Reserved && height >= c.Arrival+patienceAt(c, v.Stores) {
			t.Errorf("projected customer %d already expired (arrival %d)", c.Seq, c.Arrival)
		}
	}

	// The rendered page must not show negative timers.
	page := Render("tavern/" + v.Owner.String())
	for i := 0; i+7 < len(page); i++ {
		if page[i] == '-' && page[i+1] >= '0' && page[i+1] <= '9' && strings.HasPrefix(page[i:], "-") {
			// look for "-<digits> blocks"
			j := i + 1
			for j < len(page) && page[j] >= '0' && page[j] <= '9' {
				j++
			}
			if strings.HasPrefix(page[j:], " blocks") {
				t.Errorf("render shows negative timer at offset %d: %q", i, page[i:j+7])
			}
		}
	}

	// Projection and sync must agree on seqs at the same height.
	BuyIngredients(cross(cur), "barley", 1) // triggers sync at height
	if len(v.Customers) != len(projected) {
		t.Fatalf("sync/projection count mismatch: %d vs %d", len(v.Customers), len(projected))
	}
	for i, c := range v.Customers {
		if c.Seq != projected[i].Seq {
			t.Errorf("sync/projection seq mismatch at %d: %d vs %d", i, c.Seq, projected[i].Seq)
		}
	}
}

func TestProjectionFreesExpiredSlots(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("slotsfree")))
	v := registerAs(cur, "slotsfree")
	v.Customers = nil
	v.CustomerSeq = 0
	v.NextArrival = H0

	// At H0+200 the lookback simulates arrivals from H0+84. Maximum
	// patience is 90 blocks, so every arrival at or before H0+110 has
	// departed by now and must not hold a slot; a H0+120 Beekeeper
	// (patience 90, departs H0+210) is legitimately still seated.
	height := H0 + 200
	projected := projectedCustomers(v, height)
	eqInt(t, "projected count fills capacity", len(projected), tableCapacity(v.TablesLevel))
	for _, c := range projected {
		if c.Arrival <= H0+110 {
			t.Errorf("phantom early arrival %d holds a slot", c.Arrival)
		}
		if height >= c.Arrival+patienceAt(c, v.Stores) {
			t.Errorf("projected customer %d already expired (arrival %d)", c.Seq, c.Arrival)
		}
	}
}

// TestCustomerIdentityStability is the playthrough-#3 regression: a
// customer's seq, type, VIP roll, wanted drink, and arrival block are
// pure functions of the arrival index, so they cannot drift as height
// advances or when a sync lands between two projections.
func TestCustomerIdentityStability(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("identity")))
	v := registerAs(cur, "identity")
	addr := v.Owner.String()
	_, _, _, vipPct := customerTier(v.Stores)

	checkPure := func(label string, cs []Customer) {
		for _, c := range cs {
			if c.Seq <= 2 {
				continue // registration starters are assigned once and stored
			}
			if got := rollCustomerType(addr, c.Seq); got != c.Type {
				t.Errorf("%s: seq %d type %d, want pure-index type %d", label, c.Seq, c.Type, got)
			}
			vip, want := rollVIPChance(addr, c.Seq, vipPct)
			if vip != c.VIP || (vip && want != c.WantDrink) {
				t.Errorf("%s: seq %d VIP %v/%d, want %v/%d", label, c.Seq, c.VIP, c.WantDrink, vip, want)
			}
		}
	}
	assertStable := func(label string, earlier, later []Customer) int {
		bySeq := map[uint64]Customer{}
		for _, c := range earlier {
			bySeq[c.Seq] = c
		}
		overlap := 0
		for _, c := range later {
			old, ok := bySeq[c.Seq]
			if !ok {
				continue
			}
			overlap++
			if old.Type != c.Type || old.VIP != c.VIP || old.WantDrink != c.WantDrink || old.Arrival != c.Arrival {
				t.Errorf("%s: seq %d identity drifted: %+v -> %+v", label, c.Seq, old, c)
			}
		}
		return overlap
	}

	h1 := H0 + 300
	p1 := projectedCustomers(v, h1)
	if len(p1) == 0 {
		t.Fatal("no customers projected at H0+300")
	}
	checkPure("H0+300", p1)

	// A sync lands between the projections; sync and projection must
	// materialize identical identities at the same height.
	testing.SetHeight(h1 + 10)
	BuyIngredients(cross(cur), "barley", 1)
	pSync := projectedCustomers(v, h1+10)
	checkPure("post-sync", pSync)
	if len(v.Customers) != len(pSync) {
		t.Fatalf("sync/projection count mismatch: %d vs %d", len(v.Customers), len(pSync))
	}
	for i, c := range v.Customers {
		p := pSync[i]
		if c.Seq != p.Seq || c.Type != p.Type || c.VIP != p.VIP || c.WantDrink != p.WantDrink || c.Arrival != p.Arrival {
			t.Errorf("sync/projection identity mismatch at %d: %+v vs %+v", i, c, p)
		}
	}

	p2 := projectedCustomers(v, h1+25)
	checkPure("H0+325", p2)
	if n := assertStable("H0+300->H0+325", p1, p2); n == 0 {
		t.Error("no overlapping seqs 25 blocks apart; stability check would be vacuous")
	}
	assertStable("H0+300->post-sync", p1, pSync)
	assertStable("post-sync->H0+325", pSync, p2)

	// Seqs are issued in arrival order, one per arrival step.
	if v.CustomerSeq == 0 {
		t.Error("arrival index counter did not advance")
	}
	for i := 1; i < len(p2); i++ {
		if p2[i].Seq <= p2[i-1].Seq || p2[i].Arrival < p2[i-1].Arrival {
			t.Errorf("projected customers out of order at %d: seq %d/%d arrival %d/%d",
				i, p2[i-1].Seq, p2[i].Seq, p2[i-1].Arrival, p2[i].Arrival)
		}
	}
}

// TestStaleServeKeepsIdentity: a seq read from a Render a few blocks
// old still denotes the same customer when the serve lands — the
// payout is computed for that identity — and after the customer
// departs the same seq is cleanly rejected instead of silently
// rebound to someone else.
func TestStaleServeKeepsIdentity(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("staleserve")))
	v := registerAs(cur, "staleserve")
	noTutorial(v)
	v.Ale, v.Mead, v.Berry = 50, 50, 50
	v.BreweryLevel = 3 // unlock every drink for the matched serve below

	h := H0 + 100
	proj := projectedCustomers(v, h)
	if len(proj) == 0 {
		t.Fatal("no customers projected")
	}
	c0 := proj[len(proj)-1] // latest arrival: seated well past h+3

	drink := customerPreferred(c0.Type)
	if c0.VIP {
		drink = c0.WantDrink
	}
	if drink < 0 {
		drink = drinkAle
	}
	testing.SetHeight(h + 3)
	nonce := OpenServe(cross(cur), int(c0.Seq), drinkName(drink), testCommit)

	var seated *Customer
	for i := range v.Customers {
		if v.Customers[i].Seq == c0.Seq {
			seated = &v.Customers[i]
		}
	}
	if seated == nil {
		t.Fatal("served customer missing after open")
	}
	if seated.Type != c0.Type || seated.VIP != c0.VIP || seated.WantDrink != c0.WantDrink || seated.Arrival != c0.Arrival {
		t.Errorf("identity changed between projection and open: %+v -> %+v", c0, *seated)
	}
	if !v.Round.Matched {
		t.Error("serve should be matched for the projected customer's drink")
	}

	center := serveCenterForTest(cross(cur), v, h+4)
	before := v.Coins
	grade := submitAndSettleServe(cross(cur), v, nonce, center)
	eqStr(t, "stale serve grade", grade, "perfect")

	// Expected payout from the projected identity: tier ×1.0, combo
	// snapshot 0 (+1, or +2 for a VIP Perfect) → tip multiplier ×1.00.
	price := drinkPrice(drink)
	if c0.VIP {
		price *= 3
	}
	want := price + 6 + preferenceBonus(c0.Type)
	if featured, bonus, _ := festivalFor(seasonID(h)); drink == featured {
		want += bonus
	}
	if drink == specialDrinkForDay(dayID(h)) {
		want += specialBonusAt(drink, 100)
	}
	if goldenAt(h + 3) {
		want += 6 // Golden Hour doubles the 6-coin tip
	}
	eq64(t, "stale serve payout", v.Coins-before, want)

	// After departure the same seq is cleanly rejected.
	proj2 := projectedCustomers(v, h+4)
	if len(proj2) == 0 {
		t.Fatal("no customers projected for departure check")
	}
	c1 := proj2[0]
	testing.SetHeight(c1.Arrival + patienceAt(c1, v.Stores) + 1)
	expectPanic(t, "serve departed customer", func() {
		OpenServe(cross(cur), int(c1.Seq), "ale", testCommit)
	})
}

// TestComboSnapshotConsistency: the idle reset lands at round open, so
// the ComboAtOpen snapshot drives both the judgement bands and the tip
// multiplier. Distance 3 is Perfect under combo-0 bands but only Great
// under the narrowed combo-33 bands a stale streak would have used.
func TestComboSnapshotConsistency(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("snapshot")))
	v := registerAs(cur, "snapshot")
	noTutorial(v)
	v.Ale = 50

	// Multiplier keys off snapshot+increment: combo 5 -> 6 pays x1.50.
	v.Combo = 5
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	testing.SetHeight(H0 + 2)
	seq := addCustomer(v, custTraveler, H0+2)
	nonce := OpenServe(cross(cur), int(seq), "ale", testCommit)
	eqInt(t, "snapshot at combo 5", v.Round.ComboAtOpen, 5)
	center := serveCenterForTest(cross(cur), v, H0+3)
	before := v.Coins
	eqStr(t, "grade", submitAndSettleServe(cross(cur), v, nonce, center), "perfect")
	eqInt(t, "combo 6", v.Combo, 6)
	eq64(t, "payout x1.50", v.Coins-before, 6+9+1)

	// Idle gap: snapshot and mask reset at open; bands and multiplier
	// both use combo 0.
	v.Combo = 33
	v.MilestoneMask = 7
	v.LastSuccessHeight = H0 + 3
	testing.SetHeight(H0 + 65)
	seq = addCustomer(v, custTraveler, H0+65)
	nonce = OpenServe(cross(cur), int(seq), "ale", testCommit)
	eqInt(t, "snapshot after idle reset", v.Round.ComboAtOpen, 0)
	eqInt(t, "mask reset at open", v.MilestoneMask, 0)
	center = serveCenterForTest(cross(cur), v, H0+66)
	timing := center + 3
	if timing > 100 {
		timing = center - 3
	}
	before = v.Coins
	eqStr(t, "distance 3 perfect under snapshot bands", submitAndSettleServe(cross(cur), v, nonce, timing), "perfect")
	eqInt(t, "combo restarts at 1", v.Combo, 1)
	eq64(t, "payout x1.00 after idle", v.Coins-before, 6+6+1)

	// Render agrees: after another idle gap the page shows combo 0,
	// not the stale streak.
	testing.SetHeight(H0 + 200)
	page := Render("tavern/" + v.Owner.String())
	if !strings.Contains(page, "| Combo streak | 0 |") {
		t.Error("render should show idle-reset combo 0")
	}
}

// ---- Chain stores ----

func TestStoreCostCurve(cur realm, t *testing.T) {
	eq64(t, "store 2 cost", storeCost(2), 606)
	eq64(t, "store 3 cost", storeCost(3), 1160)
	eq64(t, "store 5 cost", storeCost(5), 2627)
	eq64(t, "store 10 cost", storeCost(10), 7962)
	eq64(t, "store 20 cost", storeCost(20), 24137)
	eq64(t, "store 30 cost", storeCost(30), 46177)
	for n := 3; n <= 30; n++ {
		if storeCost(n) <= storeCost(n-1) {
			t.Errorf("store cost not increasing at %d", n)
		}
	}
	eq64(t, "score gate 2", storeScoreGate(2), 100)
	eq64(t, "score gate 30", storeScoreGate(30), 1500)
	eqInt(t, "rival gate 4", storeRivalGate(4), -1)
	eqInt(t, "rival gate 5", storeRivalGate(5), 0)
	eqInt(t, "rival gate 9", storeRivalGate(9), 0)
	eqInt(t, "rival gate 10", storeRivalGate(10), 1)
	eqInt(t, "rival gate 20", storeRivalGate(20), 2)
	eqInt(t, "rival gate 30", storeRivalGate(30), 3)
	eq64(t, "daily rate 1 store", dailyChainRate(1), 0)
	eq64(t, "daily rate 2 stores", dailyChainRate(2), 8)
	eq64(t, "daily rate 3 stores", dailyChainRate(3), 16)
	eq64(t, "daily rate 5 stores", dailyChainRate(5), 44)
	eq64(t, "daily rate 10 stores", dailyChainRate(10), 154)
	eq64(t, "daily rate 20 stores", dailyChainRate(20), 504)
	eq64(t, "daily rate 30 stores", dailyChainRate(30), 1054)
}

func TestOpenStoreGates(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("stores")))
	v := registerAs(cur, "stores")
	eqInt(t, "starting stores", v.Stores, 1)

	expectPanic(t, "score gate", func() { OpenStore(cross(cur)) })
	v.Score = 100
	expectPanic(t, "coin gate", func() { OpenStore(cross(cur)) })
	v.Coins = 10000
	OpenStore(cross(cur))
	eqInt(t, "stores after open", v.Stores, 2)
	eq64(t, "coins after store 2", v.Coins, 10000-606)

	expectPanic(t, "store 3 score gate", func() { OpenStore(cross(cur)) })
	v.Score = 150
	OpenStore(cross(cur))
	eqInt(t, "stores 3", v.Stores, 3)
	eq64(t, "coins after store 3", v.Coins, 10000-606-1160)

	// Store 5 is district-locked behind duel rival 0.
	v.Stores = 4
	v.Score = 10000
	v.Coins = 100000
	expectPanic(t, "rival lock store 5", func() { OpenStore(cross(cur)) })
	v.HighestRivalBeaten = 0
	OpenStore(cross(cur))
	eqInt(t, "stores 5 after rival beaten", v.Stores, 5)

	// Store 10 needs rival 1.
	v.Stores = 9
	expectPanic(t, "rival lock store 10", func() { OpenStore(cross(cur)) })
	v.HighestRivalBeaten = 1
	OpenStore(cross(cur))
	eqInt(t, "stores 10", v.Stores, 10)

	v.Stores = 30
	expectPanic(t, "chain complete", func() { OpenStore(cross(cur)) })
}

func TestOpenStoreSettlesIncome(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("settle")))
	v := registerAs(cur, "settle")
	v.Stores = 2
	v.Coins = 10000
	v.Score = 1000

	testing.SetHeight(H0 + 3*blocksPerDay)
	OpenStore(cross(cur))
	// 3 days × 8 (2-store rate) settles first, then store 3 costs 1160.
	eq64(t, "coins after settle+open", v.Coins, 10000+24-1160)
	eq64(t, "chain earned", v.ChainEarned, 24)
	eqInt(t, "stores", v.Stores, 3)
	eq64(t, "claim clock restarted", v.LastChainClaimDay, dayID(H0+3*blocksPerDay))
}

func TestChainIncome(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("income")))
	v := registerAs(cur, "income")
	expectPanic(t, "no chain yet", func() { ClaimChainIncome(cross(cur)) })

	v.Stores = 2
	expectPanic(t, "nothing accrued same day", func() { ClaimChainIncome(cross(cur)) })

	testing.SetHeight(H0 + 3*blocksPerDay)
	eq64(t, "pending 3 days", pendingChainIncome(v, H0+3*blocksPerDay), 24)
	before := v.Coins
	ClaimChainIncome(cross(cur))
	eq64(t, "claimed 3 days", v.Coins-before, 24)
	eq64(t, "chain earned", v.ChainEarned, 24)
	expectPanic(t, "double claim", func() { ClaimChainIncome(cross(cur)) })

	// 10 more days accrue but the claim caps at 7 days.
	testing.SetHeight(H0 + 13*blocksPerDay)
	eq64(t, "pending capped at 7 days", pendingChainIncome(v, H0+13*blocksPerDay), 56)
	before = v.Coins
	ClaimChainIncome(cross(cur))
	eq64(t, "claimed capped", v.Coins-before, 56)
	eq64(t, "chain earned total", v.ChainEarned, 80)
}

func TestCustomerTierMultipliers(cur realm, t *testing.T) {
	cases := []struct {
		stores   int
		price    int64
		patience int64
		vip      int
	}{
		{1, 100, 100, 10}, {2, 100, 100, 10},
		{3, 150, 90, 10}, {5, 150, 90, 10},
		{6, 250, 100, 15}, {10, 250, 100, 15},
		{11, 400, 80, 20}, {30, 400, 80, 20},
	}
	for _, tc := range cases {
		_, price, patience, vip := customerTier(tc.stores)
		eq64(t, "price pct stores "+number(tc.stores), price, tc.price)
		eq64(t, "patience pct stores "+number(tc.stores), patience, tc.patience)
		eqInt(t, "vip pct stores "+number(tc.stores), vip, tc.vip)
	}
	eq64(t, "miner patience stores 3", patienceAt(Customer{Type: custMiner}, 3), 54)
	eq64(t, "vip miner patience stores 3 (min 30)", patienceAt(Customer{Type: custMiner, VIP: true}, 3), 30)
	eq64(t, "miner patience stores 11", patienceAt(Customer{Type: custMiner}, 11), 48)
	eq64(t, "beekeeper patience stores 11", patienceAt(Customer{Type: custBeekeeper}, 11), 72)

	// Higher VIP tiers strictly include the base rolls.
	addr := testutils.TestAddress("tiervip").String()
	base, rich := 0, 0
	for seq := uint64(1); seq <= 1000; seq++ {
		if vip, _ := rollVIPChance(addr, seq, 10); vip {
			base++
		}
		if vip, _ := rollVIPChance(addr, seq, 20); vip {
			rich++
		}
	}
	if rich < base || rich == 0 {
		t.Errorf("vip tier rolls: base %d rich %d", base, rich)
	}

	// Tier 3 (직장인 ×1.5): perfect miner ale = 9 price + 6 tip + 1 bonus.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("tier3")))
	v := registerAs(cur, "tier3")
	noTutorial(v)
	v.Stores = 3
	before := v.Coins
	grade := serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eqStr(t, "tier3 grade", grade, "perfect")
	eq64(t, "tier3 payout", v.Coins-before, 16)

	// Tier 11 (재벌 ×4): 24 price + 6 tip + 1 bonus.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("tier11")))
	v = registerAs(cur, "tier11")
	noTutorial(v)
	v.Stores = 11
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "tier11 payout", v.Coins-before, 31)

	// VIP stacks multiplicatively with tier: 9×3 price + 6 tip + 1 bonus.
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("tiervip")))
	v = registerAs(cur, "tiervip")
	noTutorial(v)
	v.Stores = 3
	testing.SetHeight(H0)
	seq := addVIP(v, custMiner, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale", testCommit)
	center := serveCenterForTest(cross(cur), v, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	submitAndSettleServe(cross(cur), v, nonce, center)
	eq64(t, "tier3 vip payout", v.Coins-before, 34)

	// Today's Special scales with tier: day 12 special is ale;
	// 9 price + 6 tip + 1 bonus + 4 special (6×150/200 floor).
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("tierspecial")))
	v = registerAs(cur, "tierspecial")
	noTutorial(v)
	v.Stores = 3
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", 12*blocksPerDay, 0)
	eq64(t, "tier3 special payout", v.Coins-before, 20)
}

// ---- 아파트 ----

func TestApartmentDerivation(cur realm, t *testing.T) {
	for seed := uint64(1); seed <= 200; seed++ {
		hands := apartmentHands(seed)
		counts := [4]int{}
		for _, owner := range hands {
			counts[owner]++
		}
		for owner := 0; owner < 4; owner++ {
			if counts[owner] != 2 {
				t.Fatalf("hands not a 2-each stack at seed %d: %v", seed, hands)
			}
		}
		floor := apartmentFloor(seed)
		if floor < 5 || floor > 28 {
			t.Fatalf("floor out of range at seed %d: %d", seed, floor)
		}
		hit, f2 := apartmentHit(seed)
		if f2 != floor || hit != hands[(floor-1)%8] {
			t.Fatalf("hit mismatch at seed %d", seed)
		}
	}
}

func TestApartmentFlow(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("aptflow")))
	v := registerAs(cur, "aptflow")
	noTutorial(v)
	v.Coins = 1000

	// Pick secrets for a winning and a losing stack. The seed is fixed
	// by the post-open checkpoint, so settle height cannot change it.
	pickSecret := func(startHeight int64, nonce uint64, wantWin bool) string {
		recordCheckpoint(targetEpochFor(startHeight))
		for i := 0; i < 500; i++ {
			secret := "apt-secret-" + strconv.Itoa(i)
			seed := gameSeed("GTK/APARTMENT/SEED/V2", secret, targetEpochFor(startHeight), v.Owner.String(), nonce)
			hit, _ := apartmentHit(seed)
			if (hit != 0) == wantWin {
				return secret
			}
		}
		return ""
	}

	winSecret := pickSecret(H0, 1, true)
	if winSecret == "" {
		t.Fatal("no winning apartment secret found")
	}
	testing.SetHeight(H0)
	StartApartment(cross(cur), 10, CommitOf(winSecret))
	recordCheckpoint(v.Apartment.TargetEpoch)
	result := SettleApartment(cross(cur), winSecret)
	eqStr(t, "apartment win", result, "win")
	eq64(t, "coins after win (1000-10+20)", v.Coins, 1010)
	eq64(t, "score after win", v.Score, 15)
	eqInt(t, "party wins", v.PartyWins, 1)
	eqInt(t, "drunk unchanged", v.Drunk, 0)

	loseSecret := pickSecret(H0+40, 2, false)
	if loseSecret == "" {
		t.Fatal("no losing apartment secret found")
	}
	testing.SetHeight(H0 + 40)
	StartApartment(cross(cur), 10, CommitOf(loseSecret))
	recordCheckpoint(v.Apartment.TargetEpoch)
	result = SettleApartment(cross(cur), loseSecret)
	eqStr(t, "apartment lose", result, "lose")
	eq64(t, "coins after lose", v.Coins, 1000)
	eqInt(t, "drunk after lose", v.Drunk, 1)
	eqInt(t, "party losses", v.PartyLosses, 1)

	// Expiry and guards.
	expectPanic(t, "settle without game", func() { SettleApartment(cross(cur), testSecret) })
	testing.SetHeight(H0 + 80)
	StartApartment(cross(cur), 5, testCommit)
	expectPanic(t, "double start", func() { StartApartment(cross(cur), 5, testCommit) })
	expectPanic(t, "settle same block", func() { SettleApartment(cross(cur), testSecret) })
	testing.SetHeight(H0 + 80 + revealWindowBlocks + 1)
	eqStr(t, "apartment expiry", SettleApartment(cross(cur), testSecret), "expired")
	eqInt(t, "drunk after expiry", v.Drunk, 2)
}

// ---- 훈민정음 ----

func TestHunminDictionary(cur realm, t *testing.T) {
	wantCounts := [5]int{58, 67, 70, 53, 75}
	for pair := 0; pair < 5; pair++ {
		words := strings.Split(hunminWords(pair), " ")
		eqInt(t, "word count pair "+number(pair), len(words), wantCounts[pair])
		for _, w := range words {
			got, ok := hunminWordPair(w)
			if !ok || got != pair {
				t.Errorf("word %q: got pair %d ok %v, want %d", w, got, ok, pair)
			}
		}
	}
	if _, ok := hunminWordPair("없는단어"); ok {
		t.Error("non-dictionary word resolved")
	}
	eqStr(t, "initials 0", hunminInitials(0), "ㄱㅅ")
	eqStr(t, "initials 4", hunminInitials(4), "ㅈㅅ")
}

func TestHunminFlow(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("hunmin")))
	v := registerAs(cur, "hunmin")
	v.Coins = 1000

	// Pick a secret whose AI roll answers the first exchange
	// (고수, 2% mistake rate) instead of fumbling.
	recordCheckpoint(targetEpochFor(H0))
	goodSecret := ""
	for i := 0; i < 500 && goodSecret == ""; i++ {
		secret := "hunmin-secret-" + strconv.Itoa(i)
		roll := gameSeed("GTK/HUNMIN/AI/V2", secret, targetEpochFor(H0), v.Owner.String(), 1, "1") % 100
		if int(roll) >= 2 {
			goodSecret = secret
		}
	}
	if goodSecret == "" {
		t.Fatal("no AI-answer secret found")
	}
	testing.SetHeight(H0)
	StartHunmin(cross(cur), 10, CommitOf(goodSecret))
	g := v.Hunmin
	if g == nil {
		t.Fatal("hunmin game not started")
	}
	words := strings.Split(hunminWords(g.Pair), " ")
	eq64(t, "deadline", g.Deadline, H0+hunminTurnWindow)

	expectPanic(t, "non-dictionary word", func() { SubmitWord(cross(cur), goodSecret, "없는단어") })
	other := strings.Split(hunminWords((g.Pair+1)%5), " ")[0]
	expectPanic(t, "wrong-pair word", func() { SubmitWord(cross(cur), goodSecret, other) })

	testing.SetHeight(H0 + 1)
	aiWord := SubmitWord(cross(cur), goodSecret, words[0])
	if aiWord == "win" || aiWord == "timeout" {
		t.Fatalf("expected AI word, got %q", aiWord)
	}
	if p, ok := hunminWordPair(aiWord); !ok || p != g.Pair {
		t.Errorf("AI word %q not in pair dictionary", aiWord)
	}
	eqInt(t, "used words after exchange", len(g.Used), 2)
	eq64(t, "deadline reset", g.Deadline, H0+1+hunminTurnWindow)
	expectPanic(t, "duplicate word", func() { SubmitWord(cross(cur), goodSecret, words[0]) })
	expectPanic(t, "duplicate AI word", func() { SubmitWord(cross(cur), goodSecret, aiWord) })

	// Timeout settles as a loss.
	testing.SetHeight(g.Deadline + 1)
	eqStr(t, "timeout result", SubmitWord(cross(cur), goodSecret, words[1]), "timeout")
	if v.Hunmin != nil {
		t.Error("hunmin state not cleared after timeout")
	}
	eqInt(t, "drunk after timeout", v.Drunk, 1)
	eq64(t, "coins after timeout", v.Coins, 990)
}

func TestHunminExhaustionWin(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("hunminexhaust")))
	v := registerAs(cur, "hunminexhaust")
	v.Coins = 1000
	StartHunmin(cross(cur), 10, testCommit)
	g := v.Hunmin
	words := strings.Split(hunminWords(g.Pair), " ")
	g.Used = append([]string{}, words[:len(words)-1]...)
	testing.SetHeight(H0 + 1)
	result := SubmitWord(cross(cur), testSecret, words[len(words)-1])
	eqStr(t, "exhaustion win", result, "win")
	eq64(t, "coins after win", v.Coins, 1010)
	eqInt(t, "party wins", v.PartyWins, 1)
	if v.Score <= 0 {
		t.Error("win should grant season score")
	}
}

// ---- 딸기게임 ----

func berryAIRoll(seed uint64, round int) int {
	return int(mixHash(hash64("GTK/BERRY/AI/V2",
		strconv.FormatUint(seed, 10), number(round))) % 100)
}

func TestBerryFlow(cur realm, t *testing.T) {
	for seed := uint64(1); seed <= 50; seed++ {
		for round := 1; round <= 10; round++ {
			target := berryTarget(seed, round)
			if target < 1 || target > 5 {
				t.Fatalf("berry target out of range: %d", target)
			}
		}
	}

	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("berry")))
	v := registerAs(cur, "berry")
	noTutorial(v)
	v.Coins = 1000
	StartBerry(cross(cur), 10, testCommit)
	g := v.BerryGame
	if g == nil || g.Round != 1 {
		t.Fatal("berry game not started at round 1")
	}
	expectPanic(t, "submit before reveal", func() { SubmitBerry(cross(cur), 1) })
	recordCheckpoint(g.TargetEpoch)
	reveal := RevealBerry(cross(cur), testSecret)
	if reveal != "target "+strconv.Itoa(g.Target) {
		t.Errorf("reveal result %q does not match target", reveal)
	}
	expectPanic(t, "submit same block", func() { SubmitBerry(cross(cur), g.Target) })
	expectPanic(t, "negative taps", func() { SubmitBerry(cross(cur), -1) })

	// Wrong count loses immediately (over and under both miss).
	testing.SetHeight(g.OpenHeight + 1)
	wrong := g.Target%5 + 1
	eqStr(t, "wrong taps lose", SubmitBerry(cross(cur), wrong), "lose")
	eqInt(t, "drunk after berry loss", v.Drunk, 1)
	eq64(t, "coins after berry loss", v.Coins, 990)

	// Round advance on an exact count when the AI survives, then an AI
	// fumble in round 2 wins 3x. Pick a secret with that roll pattern
	// against 초보 (35% fumble rate).
	testing.SetHeight(H0 + 40)
	recordCheckpoint(targetEpochFor(H0 + 40))
	goodSecret := ""
	for i := 0; i < 2000 && goodSecret == ""; i++ {
		secret := "berry-secret-" + strconv.Itoa(i)
		seed := gameSeed("GTK/BERRY/SEED/V2", secret, targetEpochFor(H0+40), v.Owner.String(), 2)
		if berryAIRoll(seed, 1) >= 35 && berryAIRoll(seed, 2) < 35 {
			goodSecret = secret
		}
	}
	if goodSecret == "" {
		t.Fatal("no survive-then-fumble berry secret found")
	}
	testing.SetHeight(H0 + 40)
	StartBerry(cross(cur), 10, CommitOf(goodSecret))
	g = v.BerryGame
	g.RivalID = 4 // 초보: 35% fumble rate
	recordCheckpoint(g.TargetEpoch)
	RevealBerry(cross(cur), goodSecret)
	testing.SetHeight(g.OpenHeight + 1)
	eqStr(t, "round advance", SubmitBerry(cross(cur), g.Target), "round 2")
	eqInt(t, "round 2", g.Round, 2)
	round2Open := g.OpenHeight
	testing.SetHeight(round2Open + 1)
	eqStr(t, "fumble win", SubmitBerry(cross(cur), g.Target), "win")
	eq64(t, "coins after berry win", v.Coins, 990-10+30)
	eqInt(t, "party wins", v.PartyWins, 1)
	eqInt(t, "drunk after win", v.Drunk, 0)

	// Expiry loses the match.
	testing.SetHeight(H0 + 200)
	StartBerry(cross(cur), 5, testCommit)
	recordCheckpoint(v.BerryGame.TargetEpoch)
	RevealBerry(cross(cur), testSecret)
	testing.SetHeight(v.BerryGame.OpenHeight + gameWindowBlocks + 1)
	eqStr(t, "berry expiry", SubmitBerry(cross(cur), v.BerryGame.Target), "expired")
	eqInt(t, "drunk after expiry", v.Drunk, 1)
}

func TestBerryTenRoundWin(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("berry10")))
	v := registerAs(cur, "berry10")
	noTutorial(v)
	v.Coins = 1000
	StartBerry(cross(cur), 10, testCommit)
	g := v.BerryGame
	recordCheckpoint(g.TargetEpoch)
	RevealBerry(cross(cur), testSecret)
	g.Round = berryRounds
	testing.SetHeight(g.OpenHeight + 1)
	eqStr(t, "10-round win", SubmitBerry(cross(cur), g.Target), "win")
	eq64(t, "coins after 10-round win", v.Coins, 1020)
	eq64(t, "score after win", v.Score, 15)
}

// ---- Party exclusivity + render ----

func TestPartyExclusivityNewGames(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("exclusive")))
	v := registerAs(cur, "exclusive")
	v.Coins = 10000
	StartApartment(cross(cur), 5, testCommit)
	expectPanic(t, "berry while apartment active", func() { StartBerry(cross(cur), 5, testCommit) })
	expectPanic(t, "hunmin while apartment active", func() { StartHunmin(cross(cur), 5, testCommit) })
	expectPanic(t, "br31 while apartment active", func() { StartBR31(cross(cur), 0, 5, testCommit) })
	recordCheckpoint(v.Apartment.TargetEpoch)
	SettleApartment(cross(cur), testSecret)
	StartHunmin(cross(cur), 5, testCommit)
	expectPanic(t, "berry while hunmin active", func() { StartBerry(cross(cur), 5, testCommit) })
	testing.SetHeight(v.Hunmin.Deadline + 1)
	SubmitWord(cross(cur), testSecret, "x") // settles timeout
	StartBerry(cross(cur), 5, testCommit)
	if v.BerryGame == nil {
		t.Error("berry should start after hunmin settled")
	}
}

func TestRenderChainAndParity(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("renderchain")))
	v := registerAs(cur, "renderchain")
	page := Render("tavern/" + v.Owner.String())
	for _, want := range []string{"Chain stores", "포장마차", "학생", "ClaimChainIncome", "OpenStore", "606", "아파트", "훈민정음", "딸기게임", "StartApartment", "SubmitWord", "SubmitBerry"} {
		if !strings.Contains(page, want) {
			t.Errorf("render missing %q", want)
		}
	}
	v.Stores = 3
	v.Score = 1000
	page = Render("tavern/" + v.Owner.String())
	for _, want := range []string{"동네 술집", "직장인", "1838"} {
		if !strings.Contains(page, want) {
			t.Errorf("tier render missing %q", want)
		}
	}
	v.Stores = 4
	page = Render("tavern/" + v.Owner.String())
	if !strings.Contains(page, "district locked") {
		t.Error("store 5 rival lock not rendered")
	}
	v.HighestRivalBeaten = 0
	page = Render("tavern/" + v.Owner.String())
	if !strings.Contains(page, "district unlocked") {
		t.Error("store 5 rival unlock not rendered")
	}
}

// ---- v2 security regressions ----

func TestGachaFlow(cur realm, t *testing.T) {
	// Published prize table: 5 coins 50%, 15 30%, 40 12%, 100 6%, 250 2%.
	eq64(t, "prize roll 0", gachaPrize(0), 5)
	eq64(t, "prize roll 4999", gachaPrize(4999), 5)
	eq64(t, "prize roll 5000", gachaPrize(5000), 15)
	eq64(t, "prize roll 8000", gachaPrize(8000), 40)
	eq64(t, "prize roll 9200", gachaPrize(9200), 100)
	eq64(t, "prize roll 9800", gachaPrize(9800), 250)
	eq64(t, "prize roll 9999", gachaPrize(9999), 250)

	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("gacha")))
	v := registerAs(cur, "gacha")
	expectPanic(t, "draw without ticket", func() { DrawGacha(cross(cur), testCommit) })

	// A 7-day attendance streak earns exactly one ticket.
	v.AttendInit = true
	v.LastAttendDay = dayID(H0)
	v.AttendStreak = 6
	testing.SetHeight(H0 + blocksPerDay)
	BuyIngredients(cross(cur), "barley", 1)
	eqInt(t, "streak after day 7", v.AttendStreak, 7)
	eqInt(t, "tickets after 7-day streak", v.GachaTickets, 1)

	DrawGacha(cross(cur), testCommit)
	eqInt(t, "ticket spent", v.GachaTickets, 0)
	if v.Gacha == nil {
		t.Fatal("gacha draw not active")
	}
	expectPanic(t, "double draw", func() { DrawGacha(cross(cur), testCommit) })
	expectPanic(t, "reveal before checkpoint", func() { RevealGacha(cross(cur), testSecret) })

	recordCheckpoint(v.Gacha.TargetEpoch)
	expectPanic(t, "reveal wrong secret", func() { RevealGacha(cross(cur), "wrong-secret") })
	seed := gameSeed("GTK/GACHA/V2", testSecret, v.Gacha.TargetEpoch, v.Owner.String(), v.Gacha.Nonce)
	wantPrize := gachaPrize(seed % 10000)
	before := v.Coins
	eqStr(t, "reveal result", RevealGacha(cross(cur), testSecret), "prize "+amount(wantPrize))
	eq64(t, "prize credited", v.Coins-before, wantPrize)
	if v.Gacha != nil {
		t.Error("gacha state not cleared after reveal")
	}

	// Abandoning a draw past the reveal window forfeits the ticket.
	v.GachaTickets = 1
	DrawGacha(cross(cur), testCommit)
	open := v.Gacha.OpenHeight
	testing.SetHeight(open + revealWindowBlocks + 1)
	before = v.Coins
	eqStr(t, "expired draw", RevealGacha(cross(cur), testSecret), "expired")
	eq64(t, "no prize on expiry", v.Coins, before)
	eqInt(t, "ticket not refunded", v.GachaTickets, 0)
}

func TestEntropyCheckpointGate(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("gate")))
	v := registerAs(cur, "gate")
	v.Coins = 1000
	StartUpDown(cross(cur), 10, testCommit)
	if v.UpDown == nil {
		t.Fatal("updown game not started")
	}
	// The answer seed does not exist until the post-open checkpoint is
	// recorded, so an early guess cannot be scored.
	expectPanic(t, "guess before checkpoint", func() { GuessUpDown(cross(cur), testSecret, 50) })
	recordCheckpoint(v.UpDown.TargetEpoch)
	result := GuessUpDown(cross(cur), testSecret, 50)
	if result != "up" && result != "down" && result != "correct" && result != "lose" {
		t.Errorf("unexpected guess result %q", result)
	}
}

func TestRenderEscaping(cur realm, t *testing.T) {
	resetTests()
	eqStr(t, "escapeMarkdown", escapeMarkdown("a`b[c](d)*e_f#g<h>"),
		"a\\`b\\[c\\]\\(d\\)\\*e\\_f\\#g\\<h\\>")

	out := Render("tavern/`x`[link](http://evil.example)")
	if !strings.Contains(out, "(invalid address)") {
		t.Error("injection path should render as invalid address")
	}
	if strings.Contains(out, "evil.example") {
		t.Error("injected URL must not appear in rendered output")
	}

	validKey := "g1" + strings.Repeat("a", 38)
	out = Render("tavern/" + validKey)
	if !strings.Contains(out, validKey) {
		t.Error("well-formed unknown address should be shown")
	}
	if strings.Contains(out, "(invalid address)") {
		t.Error("well-formed address must not be marked invalid")
	}

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("renderesc")))
	v := registerAs(cur, "renderesc")
	v.Score = 10
	updateLeaderboard(v)
	out = Render("leaderboard")
	if !strings.Contains(out, "renderesc") {
		t.Error("leaderboard should list the keeper by name")
	}
	if !strings.Contains(out, shortAddress(v.Owner.String())) {
		t.Error("leaderboard should show the shortened address as secondary text")
	}
	if strings.Contains(out, v.Owner.String()) {
		t.Error("leaderboard should not show the full raw address")
	}
}

func TestTavernNameDisplay(cur realm, t *testing.T) {
	resetTests()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("named")))
	v := registerAs(cur, "named")
	if v.Name != "named" {
		t.Errorf("register should store the chosen name, got %q", v.Name)
	}

	// Gender is stored at Register and shown on the tavern page.
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("gendered")))
	Register(cross(cur), "아린포차", 1)
	g := lookup(testutils.TestAddress("gendered").String())
	if g == nil || g.Gender != 1 {
		t.Fatal("register should store gender")
	}
	out := Render("tavern/" + g.Owner.String())
	if !strings.Contains(out, "아린포차") || !strings.Contains(out, "Female") {
		t.Error("tavern page should show name and gender")
	}
	expectPanic(t, "bad gender", func() {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("badgender")))
		Register(cross(cur), "ok", 3)
	})

	// Rename refreshes the leaderboard snapshot; markdown in names is
	// escaped, never injected.
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("named")))
	SetTavernName(cross(cur), "A`B[link](http://evil.example)")
	v.Score = 42
	updateLeaderboard(v)
	out = Render("leaderboard")
	if !strings.Contains(out, escapeMarkdown("A`B[link](http://evil.example)")) {
		t.Error("leaderboard should show the escaped tavern name")
	}
	if strings.Contains(out, "[link](http://evil.example)") {
		t.Error("name markdown must not inject a link")
	}
	if !strings.Contains(out, shortAddress(v.Owner.String())) {
		t.Error("leaderboard should keep the shortened address next to the name")
	}

	// Name validation: empty, over-long, and control characters panic.
	expectPanic(t, "empty name", func() { SetTavernName(cross(cur), "   ") })
	expectPanic(t, "long name", func() { SetTavernName(cross(cur), strings.Repeat("가", 33)) })
	expectPanic(t, "newline name", func() { SetTavernName(cross(cur), "a\nb") })

	// Contact line appears on the overview and leaderboard renders.
	if !strings.Contains(Render(""), "81kkll9@gmail.com") {
		t.Error("overview should show the support contact")
	}
	if !strings.Contains(Render("leaderboard"), "81kkll9@gmail.com") {
		t.Error("leaderboard should show the support contact")
	}
}

func TestCallerIdentity(cur realm, t *testing.T) {
	resetTests()
	// A realm-to-realm call (previous realm is code, not a user) is
	// rejected: a third-party realm cannot register or act for a user.
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/realm"))
	expectPanic(t, "register from realm", func() { Register(cross(cur), "dup", 0) })

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("identity2")))
	v := registerAs(cur, "identity2")
	if v == nil {
		t.Fatal("user registration should succeed")
	}

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/realm"))
	expectPanic(t, "buy from realm", func() { BuyIngredients(cross(cur), "barley", 1) })
	expectPanic(t, "gacha from realm", func() { DrawGacha(cross(cur), testCommit) })
}
