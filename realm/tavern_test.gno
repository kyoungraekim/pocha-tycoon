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
	testing.SetHeight(H0)
}

func asUser(name string) address {
	addr := testutils.TestAddress(name)
	testing.SetRealm(testing.NewUserRealm(addr))
	testing.SetOriginCaller(addr)
	return addr
}

func registerAs(cur realm, name string) *Tavern {
	addr := asUser(name)
	Register(cur)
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
	nonce := OpenServe(cur, int(seq), drink)
	center := targetCenter(cur, v, v.Round, h+1)
	timing := center + offset
	if timing > 100 {
		timing = center - offset
	}
	if timing < 0 {
		timing = center - offset
	}
	testing.SetHeight(h + 1)
	return ResolveServe(cur, nonce, timing)
}

func noTutorial(v *Tavern) {
	v.TutorialFlags = 7
	v.TutorialDone = true
}

func TestRegisterDefaults(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "register")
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
	v := registerAs(cross(cur), "duplicate")
	v.Coins = 123
	expectPanic(t, "double registration", func() { Register(cross(cur)) })
	eq64(t, "coins unchanged", v.Coins, 123)
}

func TestBuyIngredients(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "ingredients")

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
	v := registerAs(cross(cur), "badbuy")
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
	v := registerAs(cross(cur), "brew")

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
	v := registerAs(cross(cur), "unlock")

	expectPanic(t, "mead locked at brewery 1", func() { StartBrew(cross(cur), "mead") })
	expectPanic(t, "berry locked at brewery 1", func() { StartBrew(cross(cur), "berry") })

	v.BreweryLevel = 2
	StartBrew(cross(cur), "mead")
	eq64(t, "mead ready at L2 (ceil 90*95%)", v.Jobs[0].Ready, H0+86)

	resetTests()
	v = registerAs(cross(cur), "scaling")
	v.BreweryLevel = 5
	StartBrew(cross(cur), "ale")
	eq64(t, "ale ready at L5 (30*70%)", v.Jobs[0].Ready, H0+21)

	resetTests()
	v = registerAs(cross(cur), "scaling3")
	v.BreweryLevel = 3
	StartBrew(cross(cur), "berry")
	eq64(t, "berry ready at L3 (180*90%)", v.Jobs[0].Ready, H0+162)
}

func TestBrewSlots(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "slots")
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
	v := registerAs(cross(cur), "perfect")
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
		v := registerAs(cross(cur), "band"+strconv.Itoa(tc.offset))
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
	v := registerAs(cross(cur), "combo")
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
	v := registerAs(cross(cur), "idle")
	noTutorial(v)
	v.Ale = 50

	serveAt(cross(cur), v, custTraveler, "ale", H0, 0)
	eqInt(t, "combo after first", v.Combo, 1)
	// Last success at H0+1; next serve resolves at H0+63 (>60 later).
	serveAt(cross(cur), v, custTraveler, "ale", H0+62, 0)
	eqInt(t, "combo reset by idle gap", v.Combo, 1)
}

func TestRoundExpiry(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "expiry")
	noTutorial(v)
	v.Combo = 4
	v.HasSuccess = true
	v.LastSuccessHeight = H0

	seq := addCustomer(v, custTraveler, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale")
	eqInt(t, "mug consumed at open", v.Ale, 5)

	testing.SetHeight(H0 + 9)
	grade := ResolveServe(cross(cur), nonce, 50)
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
	expectPanic(t, "resolve after expiry", func() { ResolveServe(cross(cur), nonce, 50) })
}

func TestResolveGuards(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "guards")
	seq := addCustomer(v, custTraveler, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale")

	expectPanic(t, "resolve same block", func() { ResolveServe(cross(cur), nonce, 50) })
	testing.SetHeight(H0 + 1)
	expectPanic(t, "wrong nonce", func() { ResolveServe(cross(cur), nonce+1, 50) })
	expectPanic(t, "timing out of range", func() { ResolveServe(cross(cur), nonce, 101) })
	expectPanic(t, "second open while active", func() {
		seq2 := addCustomer(v, custTraveler, H0+1)
		OpenServe(cross(cur), int(seq2), "ale")
	})

	center := targetCenter(cur, v, v.Round, H0+1)
	ResolveServe(cross(cur), nonce, center)
	expectPanic(t, "replay resolved round", func() { ResolveServe(cross(cur), nonce, center) })
}

func TestOpenInterval(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "interval")
	noTutorial(v)
	v.Ale = 50

	serveAt(cross(cur), v, custTraveler, "ale", H0, 0) // opens H0, resolves H0+1
	testing.SetHeight(H0 + 1)
	expectPanic(t, "open too soon", func() {
		seq := addCustomer(v, custTraveler, H0+1)
		OpenServe(cross(cur), int(seq), "ale")
	})
	testing.SetHeight(H0 + 2)
	seq := addCustomer(v, custTraveler, H0+2)
	OpenServe(cross(cur), int(seq), "ale")
	if v.Round == nil {
		t.Error("open at +2 blocks should succeed")
	}
}

func TestCustomerArrivalsAndExpiry(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "arrivals")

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
	v := registerAs(cross(cur), "festival")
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
	v := registerAs(cross(cur), "upgrades")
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
	v := registerAs(cross(cur), "tutorial")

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
	v := registerAs(cross(cur), "quests")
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
	v := registerAs(cross(cur), "milestones")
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
	v := registerAs(cross(cur), "rescue")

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
		vs = append(vs, registerAs(cross(cur), "leader"+strconv.Itoa(i)))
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
	v := registerAs(cross(cur), "season")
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
	v := registerAs(cross(cur), "cap")
	noTutorial(v)
	v.Daily.ScoreSales = 100
	before := v.Score
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "score capped after 100 sales", v.Score, before)
	eq64(t, "sale still pays", v.LifetimeSales, 1)
}

func TestUnregisteredPanics(cur realm, t *testing.T) {
	resetTests()
	asUser("nobody")
	expectPanic(t, "buy", func() { BuyIngredients(cross(cur), "barley", 1) })
	expectPanic(t, "brew", func() { StartBrew(cross(cur), "ale") })
	expectPanic(t, "collect", func() { CollectBrews(cross(cur)) })
	expectPanic(t, "open", func() { OpenServe(cross(cur), 1, "ale") })
	expectPanic(t, "resolve", func() { ResolveServe(cross(cur), 1, 50) })
	expectPanic(t, "upgrade", func() { Upgrade(cross(cur), "tables") })
	expectPanic(t, "quest", func() { ClaimDailyQuest(cross(cur), 0) })
	expectPanic(t, "rescue", func() { ClaimRescue(cross(cur)) })
}

func TestSeasonBoundaryGuard(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "boundary")
	// Season 2 starts at 1209600; opening at 1209595 leaves only 5 blocks.
	testing.SetHeight(1209595)
	seq := addCustomer(v, custTraveler, 1209595)
	expectPanic(t, "open in final 8 blocks", func() {
		OpenServe(cross(cur), int(seq), "ale")
	})
	testing.SetHeight(1209600)
	seq = addCustomer(v, custTraveler, 1209600)
	OpenServe(cross(cur), int(seq), "ale")
	if v.Round == nil {
		t.Error("open should succeed in new season")
	}
}

func TestRender(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "render")
	home := Render("")
	if len(home) == 0 || home[:1] != "#" {
		t.Error("home render empty")
	}
	page := Render("tavern/" + v.Owner.String())
	for _, want := range []string{"Coins", "Waiting customers", "Daily quests", "180", "Golden Hour", "Today's Special", "Best combo", "CHUG DUEL", "Pip the Quick", "Games corner", "Lucky Barrel Slots", "Gnome Dice", "High-Low Cards", "Party games", "취기", "Baskin Robbins 31", "고수"} {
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
		v := registerAs(cross(cur), "golden"+strconv.FormatInt(tc.open, 10))
		noTutorial(v)
		before := v.Coins
		grade := serveAt(cross(cur), v, custMiner, "ale", tc.open, 0)
		eqStr(t, "grade", grade, "perfect")
		eq64(t, "payout open "+strconv.FormatInt(tc.open, 10), v.Coins-before, tc.want)
	}
}

func TestVIPServe(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "vip")
	noTutorial(v)

	// VIP miner wants ale; perfect serve: 3*6 price + 6 tip + 1 bonus = 25,
	// and the combo jumps by 2.
	testing.SetHeight(H0)
	seq := addVIP(v, custMiner, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale")
	if !v.Round.VIP {
		t.Error("round should snapshot VIP")
	}
	center := targetCenter(cur, v, v.Round, H0+1)
	before := v.Coins
	testing.SetHeight(H0 + 1)
	grade := ResolveServe(cross(cur), nonce, center)
	eqStr(t, "vip grade", grade, "perfect")
	eq64(t, "vip payout", v.Coins-before, 25)
	eqInt(t, "vip perfect combo +2", v.Combo, 2)
	eqInt(t, "best combo", v.BestCombo, 2)

	// VIP wants mead but gets ale: no match bonus, still 3x price and +2.
	resetTests()
	v = registerAs(cross(cur), "vipmiss")
	noTutorial(v)
	testing.SetHeight(H0)
	seq = addVIP(v, custMiner, drinkMead, H0)
	nonce = OpenServe(cross(cur), int(seq), "ale")
	if v.Round.Matched {
		t.Error("wrong drink for VIP should not match")
	}
	center = targetCenter(cur, v, v.Round, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	ResolveServe(cross(cur), nonce, center)
	eq64(t, "vip wrong-drink payout (18+6)", v.Coins-before, 24)
	eqInt(t, "combo still +2", v.Combo, 2)
}

func TestVIPpatience(cur realm, t *testing.T) {
	eq64(t, "vip miner patience", patienceOf(Customer{Type: custMiner, VIP: true}), 30)
	eq64(t, "vip beekeeper patience", patienceOf(Customer{Type: custBeekeeper, VIP: true}), 45)
	eq64(t, "regular miner patience", patienceOf(Customer{Type: custMiner}), 60)

	resetTests()
	v := registerAs(cross(cur), "vipwait")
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
	v := registerAs(cross(cur), "milestone")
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
	v = registerAs(cross(cur), "milestone20")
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
	v = registerAs(cross(cur), "milestonevip")
	noTutorial(v)
	v.Combo = 4
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	testing.SetHeight(H0)
	seq := addVIP(v, custTraveler, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale")
	center := targetCenter(cur, v, v.Round, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	ResolveServe(cross(cur), nonce, center)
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
	v := registerAs(cross(cur), "special")
	noTutorial(v)
	v.BreweryLevel = 2
	v.Mead = 5
	before := v.Coins
	serveAt(cross(cur), v, custBeekeeper, "mead", H0, 0)
	eq64(t, "special mead payout", v.Coins-before, 26)

	// Same day, ale is not special: plain 13.
	resetTests()
	v = registerAs(cross(cur), "specialale")
	noTutorial(v)
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "non-special ale payout", v.Coins-before, 13)

	// Day 11: berry is special (and festival-featured in season 1).
	// Bard + berry perfect: 18 + 6 tip + 3 bonus + 2 festival + 9 special = 38.
	resetTests()
	v = registerAs(cross(cur), "specialberry")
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
	v := registerAs(cross(cur), "narrow")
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
	v := registerAs(cross(cur), "duelwin")
	noTutorial(v)

	expectPanic(t, "rival 1 locked", func() { StartDuel(cross(cur), 1) })
	expectPanic(t, "rival out of range", func() { StartDuel(cross(cur), 4) })

	StartDuel(cross(cur), 0)
	if v.Duel == nil {
		t.Fatal("duel should be active")
	}
	expectPanic(t, "second duel while active", func() { StartDuel(cross(cur), 0) })
	expectPanic(t, "resolve same block", func() { ResolveDuel(cross(cur), 10) })

	// 120 taps at +10 blocks beats any Pip roll (max 55).
	testing.SetHeight(H0 + 10)
	before := v.Coins
	scoreBefore := v.Score
	result := ResolveDuel(cross(cur), 120)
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
	v := registerAs(cross(cur), "duellose")
	noTutorial(v)

	expectPanic(t, "resolve without duel", func() { ResolveDuel(cross(cur), 10) })

	StartDuel(cross(cur), 0)
	// At +2 blocks the cap is 24 taps; 25 is implausible and rejected.
	testing.SetHeight(H0 + 2)
	expectPanic(t, "tap cap", func() { ResolveDuel(cross(cur), 25) })
	expectPanic(t, "negative taps", func() { ResolveDuel(cross(cur), -1) })

	// 0 taps loses to any Pip roll (min 35): consolation 5 coins.
	testing.SetHeight(H0 + 10)
	before := v.Coins
	result := ResolveDuel(cross(cur), 0)
	eqStr(t, "duel result", result, "lose")
	eq64(t, "consolation", v.Coins-before, 5)
	eqInt(t, "losses", v.DuelLosses, 1)
	eqInt(t, "highest beaten unchanged", v.HighestRivalBeaten, -1)
}

func TestDuelExpiry(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "duelexpire")
	noTutorial(v)

	StartDuel(cross(cur), 0)
	testing.SetHeight(H0 + 13) // window is H+1..H+12
	before := v.Coins
	result := ResolveDuel(cross(cur), 100)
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
	v := registerAs(cross(cur), "duelscore")
	d := &DuelState{RivalID: 3, OpenHeight: H0, Nonce: 1}
	// Grimjaw: base 90 per 10 blocks, variance ±10 at elapsed 10.
	for nonce := uint64(1); nonce <= 50; nonce++ {
		d.Nonce = nonce
		s := rivalScore(v, d, 10)
		if s < 80 || s > 100 {
			t.Errorf("rivalScore nonce %d: got %d, want 80..100", nonce, s)
		}
	}
	eqInt(t, "tap cap at 10 blocks", duelTapCap(10), 120)
	eqInt(t, "tap cap at 1 block", duelTapCap(1), 12)
}

// ---- Side games ----

func TestSlotPayoutTable(cur realm, t *testing.T) {
	cases := []struct {
		a, b, c int
		want    int
	}{
		{symMug, symMug, symMug, 5},
		{symHops, symHops, symHops, 8},
		{symHoney, symHoney, symHoney, 12},
		{symBerry, symBerry, symBerry, 20},
		{symGem, symGem, symGem, 50},
		{symGnome, symGnome, symGnome, 200},
		{symGem, symGem, symGnome, 50},     // wild completes gem triple
		{symGnome, symGnome, symBerry, 20}, // two wilds complete berry triple
		{symHoney, symGnome, symHoney, 12},
		{symMug, symMug, symHops, 2},   // plain pair
		{symGnome, symMug, symHops, 2}, // wild makes a pair
		{symBlank, symBlank, symBlank, 0},
		{symBlank, symBlank, symGem, 0}, // blank pairs never pay
		{symMug, symHops, symHoney, 0},
		{symBlank, symMug, symHops, 0},
	}
	for _, tc := range cases {
		got := slotPayout(tc.a, tc.b, tc.c)
		if got != tc.want {
			t.Errorf("slotPayout(%d,%d,%d): got %d, want %d", tc.a, tc.b, tc.c, got, tc.want)
		}
	}
}

// spinPayoutAt recomputes what a spin opened at openH with the given nonce
// would pay if resolved at resolveH.
func spinPayoutAt(v *Tavern, bet int64, openH int64, nonce uint64, resolveH int64) int64 {
	a, b, c := slotSymbols(v.Owner.String(), openH, nonce, resolveH)
	return bet * int64(slotPayout(a, b, c))
}

func TestSlotsFlow(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "slots")
	noTutorial(v)

	expectPanic(t, "bad bet tier", func() { SpinSlots(cross(cur), 7) })
	expectPanic(t, "resolve without spin", func() { ResolveSlots(cross(cur)) })
	v.Coins = 4
	expectPanic(t, "insufficient coins", func() { SpinSlots(cross(cur), 5) })
	v.Coins = 180

	SpinSlots(cross(cur), 10)
	eq64(t, "bet consumed", v.Coins, 170)
	expectPanic(t, "second spin while active", func() { SpinSlots(cross(cur), 5) })
	expectPanic(t, "resolve same block", func() { ResolveSlots(cross(cur)) })

	want := spinPayoutAt(v, 10, H0, 1, H0+1)
	testing.SetHeight(H0 + 1)
	ResolveSlots(cross(cur))
	eq64(t, "payout credited", v.Coins, 170+want)
	eq64(t, "daily winnings tracked", v.Daily.SlotWinnings, want)
	if v.Spin != nil {
		t.Error("spin should be cleared")
	}

	// Expiry: bet is lost.
	testing.SetHeight(H0 + 2)
	SpinSlots(cross(cur), 5)
	before := v.Coins
	testing.SetHeight(H0 + 2 + 9)
	result := ResolveSlots(cross(cur))
	eqStr(t, "expired spin", result, "expired")
	eq64(t, "bet lost on expiry", v.Coins, before)
}

func TestSlotsDailyCap(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "slotcap")
	noTutorial(v)
	v.Coins = 10000

	// Find a spin (bet 25) paying at least 25 within its window.
	openH := H0
	nonce := v.SpinCount + 1
	resolveH := int64(-1)
	var payout int64
	for openH < H0+100000 && resolveH < 0 {
		for d := int64(1); d <= 8; d++ {
			if p := spinPayoutAt(v, 25, openH, nonce, openH+d); p >= 25 {
				resolveH, payout = openH+d, p
				break
			}
		}
		if resolveH < 0 {
			openH += 10
		}
	}
	if resolveH < 0 {
		t.Fatal("no paying spin found in search range")
	}

	// 295 already won today: only 5 more coins pay out, the rest scores.
	testing.SetHeight(openH)
	v.Daily.SlotWinnings = 295
	SpinSlots(cross(cur), 25)
	coinsBefore := v.Coins
	scoreBefore := v.Score
	testing.SetHeight(resolveH)
	ResolveSlots(cross(cur))
	eq64(t, "coin part capped at 5", v.Coins-coinsBefore, 5)
	eq64(t, "excess converted to score", v.Score-scoreBefore, payout-5)
	eq64(t, "winnings tracked gross", v.Daily.SlotWinnings, 295+payout)

	// Cap fully used: the whole payout converts to score.
	testing.SetHeight(resolveH + 10)
	openH2 := resolveH + 10
	nonce2 := v.SpinCount + 1
	resolveH2 := int64(-1)
	var payout2 int64
	for openH2 < resolveH+100000 && resolveH2 < 0 {
		for d := int64(1); d <= 8; d++ {
			if p := spinPayoutAt(v, 25, openH2, nonce2, openH2+d); p > 0 {
				resolveH2, payout2 = openH2+d, p
				break
			}
		}
		if resolveH2 < 0 {
			openH2 += 10
		}
	}
	if resolveH2 < 0 {
		t.Fatal("no paying spin found for full-cap case")
	}
	testing.SetHeight(openH2)
	SpinSlots(cross(cur), 25)
	coinsBefore = v.Coins
	scoreBefore = v.Score
	testing.SetHeight(resolveH2)
	ResolveSlots(cross(cur))
	eq64(t, "no coins past cap", v.Coins-coinsBefore, 0)
	eq64(t, "all converted to score", v.Score-scoreBefore, payout2)
}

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
	v := registerAs(cross(cur), "dice")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "bad bet tier", func() { RollDice(cross(cur), 3) })
	expectPanic(t, "resolve without roll", func() { ResolveDice(cross(cur)) })

	// Play rolls until each outcome class has been seen; every payout and
	// record update is checked against the recomputed outcome.
	seen := map[string]bool{}
	h := H0
	for i := 0; i < 200 && len(seen) < 4; i++ {
		testing.SetHeight(h)
		RollDice(cross(cur), 10)
		nonce := v.Dice.Nonce
		// Pick the first resolve height in the window.
		p1, p2, r1, r2 := diceRolls(v.Owner.String(), h, nonce, h+1)
		mult, result := diceOutcome(p1, p2, r1, r2)
		before := v.Coins
		testing.SetHeight(h + 1)
		ResolveDice(cross(cur))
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

	// Expiry counts as a loss and keeps the bet.
	testing.SetHeight(h)
	RollDice(cross(cur), 5)
	losses := v.DiceLosses
	before := v.Coins
	testing.SetHeight(h + 9)
	result := ResolveDice(cross(cur))
	eqStr(t, "expired roll", result, "expired")
	eqInt(t, "expiry is a loss", v.DiceLosses, losses+1)
	eq64(t, "bet lost", v.Coins, before)
}

func TestHighLowFlow(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "highlow")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "bad bet tier", func() { StartHighLow(cross(cur), 7) })
	expectPanic(t, "guess without game", func() { GuessHighLow(cross(cur), true) })
	expectPanic(t, "cashout without game", func() { CashOutHighLow(cross(cur)) })

	StartHighLow(cross(cur), 10)
	eq64(t, "bet consumed", v.Coins, 9990)
	expectPanic(t, "second game while active", func() { StartHighLow(cross(cur), 5) })
	expectPanic(t, "cashout before any guess", func() { CashOutHighLow(cross(cur)) })

	// Guess correctly three times by computing the next card in advance.
	h := H0
	for streak := 1; streak <= 3; streak++ {
		h++
		testing.SetHeight(h)
		next := highLowCard(v.Owner.String(), v.HighLow.Nonce, v.HighLow.Streak+1, h)
		if next == v.HighLow.Card {
			h++ // tie would lose; pick another height
			testing.SetHeight(h)
			next = highLowCard(v.Owner.String(), v.HighLow.Nonce, v.HighLow.Streak+1, h)
		}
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
	testing.SetHeight(h + 1)
	StartHighLow(cross(cur), 25)
	h++
	testing.SetHeight(h)
	next := highLowCard(v.Owner.String(), v.HighLow.Nonce, 1, h)
	if next == v.HighLow.Card {
		h++
		testing.SetHeight(h)
		next = highLowCard(v.Owner.String(), v.HighLow.Nonce, 1, h)
	}
	before = v.Coins
	result := GuessHighLow(cross(cur), next < v.HighLow.Card) // wrong direction
	eqStr(t, "wrong guess", result, "lose")
	eq64(t, "pot lost", v.Coins, before)
	if v.HighLow != nil {
		t.Error("game should end on wrong guess")
	}

	// Tie loses too.
	testing.SetHeight(h + 1)
	StartHighLow(cross(cur), 5)
	tieH := int64(-1)
	for hh := h + 2; hh < h+500; hh++ {
		if highLowCard(v.Owner.String(), v.HighLow.Nonce, 1, hh) == v.HighLow.Card {
			tieH = hh
			break
		}
	}
	if tieH < 0 {
		t.Fatal("no tie height found")
	}
	testing.SetHeight(tieH)
	result = GuessHighLow(cross(cur), true)
	eqStr(t, "tie loses", result, "lose")

	// Insufficient balance.
	v.Coins = 4
	expectPanic(t, "insufficient coins", func() { StartHighLow(cross(cur), 5) })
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
	v := registerAs(cross(cur), "br31gosu")
	noTutorial(v)

	// 고수 (2% mistake): find heights where the AI does not mistake and
	// verify it always takes the key move.
	g := &BR31State{RivalID: 0, Nonce: 7}
	for _, count := range []int{0, 3, 5, 9, 13, 21, 27, 29} {
		g.Count = count
		found := false
		for h := H0; h < H0+500; h++ {
			seed := mixHash(hash64("GTK/BR31/AI", v.Owner.String(), strconv.FormatUint(g.Nonce, 10), number(count), amount(h)))
			if int(seed%100) >= 2 {
				eqInt(t, "gosu move at count "+strconv.Itoa(count), aiBR31Move(v, g, h), br31OptimalMove(count))
				found = true
				break
			}
		}
		if !found {
			t.Fatalf("no non-mistake height found for count %d", count)
		}
	}

	// Mistake deviation exists: some height makes 고수 leave the key move.
	g.Count = 5 // optimal is 1 (to 6)
	deviated := false
	for h := H0; h < H0+5000; h++ {
		if aiBR31Move(v, g, h) != 1 {
			deviated = true
			break
		}
	}
	if !deviated {
		t.Error("expected a mistake deviation for 고수 within 5000 heights")
	}
}

func TestBR31FullGameWin(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "br31win")
	noTutorial(v)
	v.Coins = 1000

	StartBR31(cross(cur), 0, 10) // vs 고수
	eq64(t, "bet consumed", v.Coins, 990)
	expectPanic(t, "count 0", func() { PlayBR31(cross(cur), 0) })
	expectPanic(t, "count 4", func() { PlayBR31(cross(cur), 4) })

	// Optimal player: always take the next key. Taking 2 first forces
	// the win against any reply.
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
		r := PlayBR31(cross(cur), move)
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
	v := registerAs(cross(cur), "br31lose")
	noTutorial(v)
	v.Coins = 1000

	// Lose to 승부욕 (rival 2) by always saying 3 numbers, choosing
	// heights where the AI plays optimally (takes keys 6,10,...,30).
	h := H0
	loseOnce := func() {
		testing.SetHeight(h)
		StartBR31(cross(cur), 2, 10)
		for i := 0; i < 40 && v.BR31 != nil; i++ {
			h++
			// Find a height where the AI reply will be optimal: the AI
			// moves after our +3, so check the roll at count+3.
			for {
				seed := mixHash(hash64("GTK/BR31/AI", v.Owner.String(),
					strconv.FormatUint(v.BR31.Nonce, 10), number(v.BR31.Count+3), amount(h)))
				if int(seed%100) >= 10+4*v.BR31.AIDrunk {
					break
				}
				h++
			}
			testing.SetHeight(h)
			PlayBR31(cross(cur), 3)
		}
	}
	loseOnce()
	eqInt(t, "party losses", v.PartyLosses, 1)
	eqInt(t, "drunk +1", v.Drunk, 1)
	eqInt(t, "loss streak", v.PartyLossStreak, 1)

	// Rematch: win with optimal play; 승부욕 pays 2.5x (200 + 50 streak).
	h++
	testing.SetHeight(h)
	StartBR31(cross(cur), 2, 10)
	before := v.Coins
	result := ""
	for i := 0; i < 40 && result == ""; i++ {
		h++
		testing.SetHeight(h)
		move := br31OptimalMove(v.BR31.Count)
		if move == 0 {
			move = 1
		}
		r := PlayBR31(cross(cur), move)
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
	v := registerAs(cross(cur), "updown")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "guess without game", func() { GuessUpDown(cross(cur), 25) })
	StartUpDown(cross(cur), 10)
	target := upDownTarget(v.Owner.String(), v.UpDown.Nonce, v.UpDown.OpenHeight)
	if upDownCommit(v.Owner.String(), v.UpDown.Nonce, v.UpDown.OpenHeight) != v.UpDown.Commit {
		t.Fatal("commit does not match recomputed target/salt")
	}
	expectPanic(t, "guess out of range", func() { GuessUpDown(cross(cur), 51) })
	expectPanic(t, "second party game", func() { StartBR31(cross(cur), 0, 5) })

	// Direction feedback, then correct on guess 2 -> 5x.
	wrong := target - 1
	if wrong < 1 {
		wrong = target + 1
	}
	wantDir := "up"
	if wrong > target {
		wantDir = "down"
	}
	eqStr(t, "direction", GuessUpDown(cross(cur), wrong), wantDir)
	before := v.Coins
	eqStr(t, "correct", GuessUpDown(cross(cur), target), "correct")
	eq64(t, "5x payout", v.Coins-before, 50)
	eqInt(t, "party wins", v.PartyWins, 1)

	// Reward tiers: correct on guess 5 -> 3x; guess 7 -> 2x; guess 8 -> 1x.
	tiers := []struct {
		guesses int
		mult    int64
	}{{5, 3}, {7, 2}, {8, 1}}
	for _, tc := range tiers {
		StartUpDown(cross(cur), 10)
		target = upDownTarget(v.Owner.String(), v.UpDown.Nonce, v.UpDown.OpenHeight)
		wrong = target - 1
		if wrong < 1 {
			wrong = target + 1
		}
		for g := 1; g < tc.guesses; g++ {
			GuessUpDown(cross(cur), wrong)
		}
		before = v.Coins
		GuessUpDown(cross(cur), target)
		eq64(t, "tier payout guesses "+strconv.Itoa(tc.guesses), v.Coins-before, 10*tc.mult)
	}

	// Eight wrong guesses lose and add 취기.
	StartUpDown(cross(cur), 10)
	target = upDownTarget(v.Owner.String(), v.UpDown.Nonce, v.UpDown.OpenHeight)
	wrong = target - 1
	if wrong < 1 {
		wrong = target + 1
	}
	drunkBefore := v.Drunk
	result := ""
	for g := 0; g < 8; g++ {
		result = GuessUpDown(cross(cur), wrong)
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
	v := registerAs(cross(cur), "g369")
	noTutorial(v)
	v.Coins = 10000

	expectPanic(t, "play without game", func() { Play369(cross(cur), 0) })
	Start369(cross(cur), 10)
	eqInt(t, "first number", v.G369.Number, 1)
	eqInt(t, "first rival rotates to 고수", v.G369.RivalID, 0)
	expectPanic(t, "claps out of range", func() { Play369(cross(cur), 3) })
	expectPanic(t, "second party game", func() { StartUpDown(cross(cur), 5) })

	// Wrong clap on 1 (needs 0) ends the match.
	eqStr(t, "wrong clap loses", Play369(cross(cur), 1), "lose")
	eqInt(t, "drunk +1", v.Drunk, 1)
	eqInt(t, "party losses", v.PartyLosses, 1)

	// Correct play advances by 2 per round while the AI survives.
	Start369(cross(cur), 10)
	eqInt(t, "second rival rotates", v.G369.RivalID, 1)
	h := H0
	advanced := false
	for i := 0; i < 10 && v.G369 != nil; i++ {
		h++
		// Pick a height where the AI does not mistake on its number.
		for ai369Mistakes(v, v.G369, v.G369.Number+1, h) {
			h++
		}
		testing.SetHeight(h)
		before := v.G369.Number
		r := Play369(cross(cur), clapCount(before))
		if r == "number "+strconv.Itoa(before+2) {
			advanced = true
		}
	}
	if !advanced {
		t.Error("369 did not advance by 2 on correct play")
	}

	// AI mistake ends the match with a win.
	if v.G369 == nil {
		Start369(cross(cur), 10)
	}
	h++
	for !ai369Mistakes(v, v.G369, v.G369.Number+1, h) {
		h++
	}
	testing.SetHeight(h)
	survived := v.G369.Number + 1
	before := v.Coins
	eqStr(t, "ai mistake wins", Play369(cross(cur), clapCount(v.G369.Number)), "win")
	wantPayout := int64(10) + 2*int64(survived/10)
	if survived >= 50 {
		wantPayout += 50
	}
	eq64(t, "369 payout", v.Coins-before, wantPayout)

	// Surviving to 99 wins outright with the 50+ bonus.
	Start369(cross(cur), 25)
	v.G369.Number = 99
	before = v.Coins
	eqStr(t, "win at 99", Play369(cross(cur), 2), "win")
	eq64(t, "99 payout (25 + 18 + 50)", v.Coins-before, 93)
}

func TestDrunkLockout(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "drunk")
	noTutorial(v)
	v.Coins = 10000

	// Four losses -> 취기 4; one win -> 3; two losses -> 5 (lockout).
	lose369 := func() {
		Start369(cross(cur), 5)
		Play369(cross(cur), 1) // wrong on number 1
	}
	lose369()
	lose369()
	lose369()
	lose369()
	eqInt(t, "drunk 4", v.Drunk, 4)

	Start369(cross(cur), 5)
	v.G369.Number = 99
	Play369(cross(cur), 2)
	eqInt(t, "win sobers to 3", v.Drunk, 3)

	lose369()
	lose369()
	eqInt(t, "drunk 5", v.Drunk, 5)
	expectPanic(t, "locked at drunk 5", func() { Start369(cross(cur), 5) })
	expectPanic(t, "br31 locked too", func() { StartBR31(cross(cur), 0, 5) })
	expectPanic(t, "updown locked too", func() { StartUpDown(cross(cur), 5) })

	// After 600 blocks of rest, 취기 resets to 2 and games reopen.
	restUntil := v.RestUntil
	testing.SetHeight(restUntil - 1)
	expectPanic(t, "still resting", func() { Start369(cross(cur), 5) })
	testing.SetHeight(restUntil)
	Start369(cross(cur), 5)
	eqInt(t, "drunk reset to 2 after rest", v.Drunk, 2)
	if v.G369 == nil {
		t.Error("party game should start after rest")
	}
}

// ---- Render projection expiry (bug regression) ----

func TestRenderProjectionExpiry(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "projection")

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
	v := registerAs(cross(cur), "slotsfree")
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
	v := registerAs(cross(cur), "identity")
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
	v := registerAs(cross(cur), "staleserve")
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
	nonce := OpenServe(cross(cur), int(c0.Seq), drinkName(drink))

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

	center := targetCenter(cur, v, v.Round, h+4)
	before := v.Coins
	testing.SetHeight(h + 4)
	grade := ResolveServe(cross(cur), nonce, center)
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
		OpenServe(cross(cur), int(c1.Seq), "ale")
	})
}

// TestComboSnapshotConsistency: the idle reset lands at round open, so
// the ComboAtOpen snapshot drives both the judgement bands and the tip
// multiplier. Distance 3 is Perfect under combo-0 bands but only Great
// under the narrowed combo-33 bands a stale streak would have used.
func TestComboSnapshotConsistency(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "snapshot")
	noTutorial(v)
	v.Ale = 50

	// Multiplier keys off snapshot+increment: combo 5 -> 6 pays x1.50.
	v.Combo = 5
	v.HasSuccess = true
	v.LastSuccessHeight = H0
	testing.SetHeight(H0 + 2)
	seq := addCustomer(v, custTraveler, H0+2)
	nonce := OpenServe(cross(cur), int(seq), "ale")
	eqInt(t, "snapshot at combo 5", v.Round.ComboAtOpen, 5)
	center := targetCenter(cur, v, v.Round, H0+3)
	before := v.Coins
	testing.SetHeight(H0 + 3)
	eqStr(t, "grade", ResolveServe(cross(cur), nonce, center), "perfect")
	eqInt(t, "combo 6", v.Combo, 6)
	eq64(t, "payout x1.50", v.Coins-before, 6+9+1)

	// Idle gap: snapshot and mask reset at open; bands and multiplier
	// both use combo 0.
	v.Combo = 33
	v.MilestoneMask = 7
	v.LastSuccessHeight = H0 + 3
	testing.SetHeight(H0 + 65)
	seq = addCustomer(v, custTraveler, H0+65)
	nonce = OpenServe(cross(cur), int(seq), "ale")
	eqInt(t, "snapshot after idle reset", v.Round.ComboAtOpen, 0)
	eqInt(t, "mask reset at open", v.MilestoneMask, 0)
	center = targetCenter(cur, v, v.Round, H0+66)
	timing := center + 3
	if timing > 100 {
		timing = center - 3
	}
	before = v.Coins
	testing.SetHeight(H0 + 66)
	eqStr(t, "distance 3 perfect under snapshot bands", ResolveServe(cross(cur), nonce, timing), "perfect")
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
	v := registerAs(cross(cur), "stores")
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
	v := registerAs(cross(cur), "settle")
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
	v := registerAs(cross(cur), "income")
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
	v := registerAs(cross(cur), "tier3")
	noTutorial(v)
	v.Stores = 3
	before := v.Coins
	grade := serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eqStr(t, "tier3 grade", grade, "perfect")
	eq64(t, "tier3 payout", v.Coins-before, 16)

	// Tier 11 (재벌 ×4): 24 price + 6 tip + 1 bonus.
	resetTests()
	v = registerAs(cross(cur), "tier11")
	noTutorial(v)
	v.Stores = 11
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", H0, 0)
	eq64(t, "tier11 payout", v.Coins-before, 31)

	// VIP stacks multiplicatively with tier: 9×3 price + 6 tip + 1 bonus.
	resetTests()
	v = registerAs(cross(cur), "tiervip")
	noTutorial(v)
	v.Stores = 3
	testing.SetHeight(H0)
	seq := addVIP(v, custMiner, drinkAle, H0)
	nonce := OpenServe(cross(cur), int(seq), "ale")
	center := targetCenter(cur, v, v.Round, H0+1)
	before = v.Coins
	testing.SetHeight(H0 + 1)
	ResolveServe(cross(cur), nonce, center)
	eq64(t, "tier3 vip payout", v.Coins-before, 34)

	// Today's Special scales with tier: day 12 special is ale;
	// 9 price + 6 tip + 1 bonus + 4 special (6×150/200 floor).
	resetTests()
	v = registerAs(cross(cur), "tierspecial")
	noTutorial(v)
	v.Stores = 3
	before = v.Coins
	serveAt(cross(cur), v, custMiner, "ale", 12*blocksPerDay, 0)
	eq64(t, "tier3 special payout", v.Coins-before, 20)
}

// ---- 아파트 ----

func TestApartmentDerivation(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "aptderive")
	g := &ApartmentState{Nonce: 7}
	for h := int64(1); h <= 200; h++ {
		hands := apartmentHands(v, g, H0+h)
		counts := [4]int{}
		for _, owner := range hands {
			counts[owner]++
		}
		for owner := 0; owner < 4; owner++ {
			if counts[owner] != 2 {
				t.Fatalf("hands not a 2-each stack at +%d: %v", h, hands)
			}
		}
		floor := apartmentFloor(v, g, H0+h)
		if floor < 5 || floor > 28 {
			t.Fatalf("floor out of range at +%d: %d", h, floor)
		}
		hit, f2 := apartmentHit(v, g, H0+h)
		if f2 != floor || hit != hands[(floor-1)%8] {
			t.Fatalf("hit mismatch at +%d", h)
		}
	}
}

func TestApartmentFlow(cur realm, t *testing.T) {
	// Find a start offset with both a winning and a losing resolve height.
	var winH, loseH int64
	var v *Tavern
	for s := int64(0); s < 40 && (winH == 0 || loseH == 0); s++ {
		resetTests()
		v = registerAs(cross(cur), "aptflow")
		v.Coins = 1000
		testing.SetHeight(H0 + s)
		StartApartment(cross(cur), 10)
		for h := int64(1); h <= gameWindowBlocks; h++ {
			hit, _ := apartmentHit(v, v.Apartment, H0+s+h)
			if hit != 0 && winH == 0 {
				winH = H0 + s + h
			}
			if hit == 0 && loseH == 0 {
				loseH = H0 + s + h
			}
		}
		if winH == 0 || loseH == 0 {
			winH, loseH = 0, 0
		}
	}
	if winH == 0 || loseH == 0 {
		t.Fatal("could not find apartment win/lose heights")
	}

	testing.SetHeight(winH)
	result := ResolveApartment(cross(cur))
	eqStr(t, "apartment win", result, "win")
	eq64(t, "coins after win (1000-10+20)", v.Coins, 1010)
	eq64(t, "score after win", v.Score, 15)
	eqInt(t, "party wins", v.PartyWins, 1)
	eqInt(t, "drunk unchanged", v.Drunk, 0)

	testing.SetHeight(loseH)
	StartApartment(cross(cur), 10)
	// Recompute the losing height for this fresh game.
	loseAt := int64(0)
	for h := int64(1); h <= gameWindowBlocks; h++ {
		if hit, _ := apartmentHit(v, v.Apartment, loseH+h); hit == 0 {
			loseAt = loseH + h
			break
		}
	}
	if loseAt == 0 {
		t.Fatal("no losing height for second apartment game")
	}
	testing.SetHeight(loseAt)
	result = ResolveApartment(cross(cur))
	eqStr(t, "apartment lose", result, "lose")
	eq64(t, "coins after lose", v.Coins, 1000)
	eqInt(t, "drunk after lose", v.Drunk, 1)
	eqInt(t, "party losses", v.PartyLosses, 1)

	// Expiry and guards.
	expectPanic(t, "resolve without game", func() { ResolveApartment(cross(cur)) })
	testing.SetHeight(loseAt + 10)
	StartApartment(cross(cur), 5)
	expectPanic(t, "double start", func() { StartApartment(cross(cur), 5) })
	expectPanic(t, "resolve same block", func() { ResolveApartment(cross(cur)) })
	testing.SetHeight(loseAt + 10 + gameWindowBlocks + 1)
	eqStr(t, "apartment expiry", ResolveApartment(cross(cur)), "expired")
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
	v := registerAs(cross(cur), "hunmin")
	v.Coins = 1000
	StartHunmin(cross(cur), 10)
	g := v.Hunmin
	if g == nil {
		t.Fatal("hunmin game not started")
	}
	words := strings.Split(hunminWords(g.Pair), " ")
	eq64(t, "deadline", g.Deadline, H0+hunminTurnWindow)

	expectPanic(t, "non-dictionary word", func() { SubmitWord(cross(cur), "없는단어") })
	other := strings.Split(hunminWords((g.Pair+1)%5), " ")[0]
	expectPanic(t, "wrong-pair word", func() { SubmitWord(cross(cur), other) })

	// Find a height where the AI (고수, 2%) answers instead of fumbling.
	_, mistakePct, _ := partyRival(g.RivalID)
	exchangeAt := int64(0)
	for h := H0 + 1; h < H0+200; h++ {
		roll := mixHash(hash64("GTK/HUNMIN/AI", v.Owner.String(),
			strconv.FormatUint(g.Nonce, 10), "1", amount(h))) % 100
		if int(roll) >= mistakePct {
			exchangeAt = h
			break
		}
	}
	if exchangeAt == 0 {
		t.Fatal("no AI-answer height found")
	}
	testing.SetHeight(exchangeAt)
	aiWord := SubmitWord(cross(cur), words[0])
	if aiWord == "win" || aiWord == "timeout" {
		t.Fatalf("expected AI word, got %q", aiWord)
	}
	if p, ok := hunminWordPair(aiWord); !ok || p != g.Pair {
		t.Errorf("AI word %q not in pair dictionary", aiWord)
	}
	eqInt(t, "used words after exchange", len(g.Used), 2)
	eq64(t, "deadline reset", g.Deadline, exchangeAt+hunminTurnWindow)
	expectPanic(t, "duplicate word", func() { SubmitWord(cross(cur), words[0]) })
	expectPanic(t, "duplicate AI word", func() { SubmitWord(cross(cur), aiWord) })

	// Timeout settles as a loss.
	testing.SetHeight(g.Deadline + 1)
	eqStr(t, "timeout result", SubmitWord(cross(cur), words[1]), "timeout")
	if v.Hunmin != nil {
		t.Error("hunmin state not cleared after timeout")
	}
	eqInt(t, "drunk after timeout", v.Drunk, 1)
	eq64(t, "coins after timeout", v.Coins, 990)
}

func TestHunminExhaustionWin(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "hunminexhaust")
	v.Coins = 1000
	StartHunmin(cross(cur), 10)
	g := v.Hunmin
	words := strings.Split(hunminWords(g.Pair), " ")
	g.Used = append([]string{}, words[:len(words)-1]...)
	testing.SetHeight(H0 + 1)
	result := SubmitWord(cross(cur), words[len(words)-1])
	eqStr(t, "exhaustion win", result, "win")
	eq64(t, "coins after win", v.Coins, 1010)
	eqInt(t, "party wins", v.PartyWins, 1)
	if v.Score <= 0 {
		t.Error("win should grant season score")
	}
}

// ---- 딸기게임 ----

func berryRoll(v *Tavern, g *BerryState, height int64) int {
	return int(mixHash(hash64("GTK/BERRY/AI", v.Owner.String(),
		strconv.FormatUint(g.Nonce, 10), number(g.Round), amount(height))) % 100)
}

func TestBerryFlow(cur realm, t *testing.T) {
	for round := 1; round <= 10; round++ {
		for h := int64(0); h < 50; h++ {
			target := berryTarget(testutils.TestAddress("berry").String(), 3, round, H0+h)
			if target < 1 || target > 5 {
				t.Fatalf("berry target out of range: %d", target)
			}
		}
	}

	resetTests()
	v := registerAs(cross(cur), "berry")
	v.Coins = 1000
	StartBerry(cross(cur), 10)
	g := v.BerryGame
	if g == nil || g.Round != 1 {
		t.Fatal("berry game not started at round 1")
	}
	expectPanic(t, "submit same block", func() { SubmitBerry(cross(cur), g.Target) })
	expectPanic(t, "negative taps", func() { SubmitBerry(cross(cur), -1) })

	// Wrong count loses immediately (over and under both miss).
	testing.SetHeight(H0 + 1)
	wrong := g.Target%5 + 1
	eqStr(t, "wrong taps lose", SubmitBerry(cross(cur), wrong), "lose")
	eqInt(t, "drunk after berry loss", v.Drunk, 1)
	eq64(t, "coins after berry loss", v.Coins, 990)

	// Round advance on an exact count when the AI survives.
	testing.SetHeight(H0 + 10)
	StartBerry(cross(cur), 10)
	g = v.BerryGame
	g.RivalID = 4 // 초보: 35% fumble rate gives both outcomes in-window
	_, mistakePct, _ := partyRival(g.RivalID)
	surviveAt, fumbleAt := int64(0), int64(0)
	for h := int64(1); h <= gameWindowBlocks; h++ {
		if berryRoll(v, g, H0+10+h) >= mistakePct && surviveAt == 0 {
			surviveAt = H0 + 10 + h
		}
		if berryRoll(v, g, H0+10+h) < mistakePct && fumbleAt == 0 {
			fumbleAt = H0 + 10 + h
		}
	}
	if surviveAt == 0 || fumbleAt == 0 {
		t.Fatal("berry window lacks survive/fumble heights")
	}
	testing.SetHeight(surviveAt)
	eqStr(t, "round advance", SubmitBerry(cross(cur), g.Target), "round 2")
	eqInt(t, "round 2", g.Round, 2)
	eq64(t, "round 2 open height", g.OpenHeight, surviveAt)

	// AI fumble in round 2 wins 3x.
	fumble2 := int64(0)
	for h := int64(1); h <= gameWindowBlocks; h++ {
		if berryRoll(v, g, surviveAt+h) < mistakePct {
			fumble2 = surviveAt + h
			break
		}
	}
	if fumble2 == 0 {
		// Force the 10-round path instead: jump to round 10.
		g.Round = berryRounds
		testing.SetHeight(surviveAt + 1)
		eqStr(t, "10-round win", SubmitBerry(cross(cur), g.Target), "win")
	} else {
		testing.SetHeight(fumble2)
		eqStr(t, "fumble win", SubmitBerry(cross(cur), g.Target), "win")
	}
	eq64(t, "coins after berry win", v.Coins, 990-10+30)
	eqInt(t, "party wins", v.PartyWins, 1)
	eqInt(t, "drunk after win", v.Drunk, 0)

	// Expiry loses the match.
	testing.SetHeight(H0 + 100)
	StartBerry(cross(cur), 5)
	testing.SetHeight(H0 + 100 + gameWindowBlocks + 1)
	eqStr(t, "berry expiry", SubmitBerry(cross(cur), v.BerryGame.Target), "expired")
	eqInt(t, "drunk after expiry", v.Drunk, 1)
}

func TestBerryTenRoundWin(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "berry10")
	v.Coins = 1000
	StartBerry(cross(cur), 10)
	g := v.BerryGame
	g.Round = berryRounds
	testing.SetHeight(H0 + 1)
	eqStr(t, "10-round win", SubmitBerry(cross(cur), g.Target), "win")
	eq64(t, "coins after 10-round win", v.Coins, 1020)
	eq64(t, "score after win", v.Score, 15)
}

// ---- Party exclusivity + render ----

func TestPartyExclusivityNewGames(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "exclusive")
	v.Coins = 10000
	StartApartment(cross(cur), 5)
	expectPanic(t, "berry while apartment active", func() { StartBerry(cross(cur), 5) })
	expectPanic(t, "hunmin while apartment active", func() { StartHunmin(cross(cur), 5) })
	expectPanic(t, "br31 while apartment active", func() { StartBR31(cross(cur), 0, 5) })
	testing.SetHeight(H0 + 1)
	ResolveApartment(cross(cur))
	StartHunmin(cross(cur), 5)
	expectPanic(t, "berry while hunmin active", func() { StartBerry(cross(cur), 5) })
	testing.SetHeight(v.Hunmin.Deadline + 1)
	SubmitWord(cross(cur), "x") // settles timeout
	StartBerry(cross(cur), 5)
	if v.BerryGame == nil {
		t.Error("berry should start after hunmin settled")
	}
}

func TestRenderChainAndParity(cur realm, t *testing.T) {
	resetTests()
	v := registerAs(cross(cur), "renderchain")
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
