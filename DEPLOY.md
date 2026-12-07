# Deploying Pocha Tycoon: God of Drinking Games to Onyx testnet

Everything is prepared so the only steps left are yours: creating your
key, claiming faucet GNOT, and signing the deploy transaction. Nobody
else can do those for you — your key and password never leave your
machine, and you should never share them with anyone (including AI
assistants).

Network facts used below (Onyx, the current Gno.land testnet):

| Item | Value |
| --- | --- |
| Chain ID | `onyx-1` |
| RPC | `https://rpc.onyx.testnets.gno.land:443` |
| Faucet | https://faucet.gno.land (pick **ONYX-1**) |
| Gnoweb | `https://onyx.testnets.gno.land/r/<your-address>/tavern` |
| Block time | ~5 seconds |

## Step 0 — Set your variables

Run these in your terminal and keep the same terminal open. Replace
the two placeholder values with your own (you will know your address
after Step 2; come back and set `ADDR` then).

```sh
KEY=tavern-deploy          # name for your deploy key (any name)
ADDR=g1YOURADDRESS         # <-- replace with your g1... address after Step 2
RPC=https://rpc.onyx.testnets.gno.land:443
```

## Step 1 — Install gnokey

You need Go installed. Verify Go first, then build only gnokey.
Check each step's output before continuing — if a gate fails, stop
and fix that step instead of running the next command:

```sh
git clone https://github.com/gnolang/gno.git
cd gno
/usr/local/go/bin/go version   # gate: must print a Go version (verified on the deploy machine: go1.23.4 darwin/arm64). If this fails, fix the Go install/PATH first.
ls gno.land/cmd/gnokey         # gate: the gnokey source directory must exist
mkdir -p build
/usr/local/go/bin/go build -o build/gnokey ./gno.land/cmd/gnokey
./build/gnokey version         # expect: gnokey version: develop
```

(If you already have `gnokey` from earlier work — on the deploy
machine it is at `~/gno/build/gnokey` — just make sure
`~/gno/build/gnokey version` runs, and skip this step. The commands
below write `gnokey`; use `~/gno/build/gnokey` instead if it is
not on your PATH.)

## Step 2 — Create your deploy key (you do this yourself)

```sh
gnokey add $KEY
```

- Choose a strong password when prompted. **You type it yourself;
  never paste it into chat or share it.**
- gnokey prints a 24-word mnemonic. Write it down offline (paper).
  It is the only way to recover the key.
- To import an existing mnemonic instead: `gnokey add $KEY --recover`.

Then get your address and set `ADDR` from Step 0:

```sh
gnokey list
# 0. tavern-deploy (local) - addr: g1...   <-- copy this into ADDR
ADDR=g1...paste-your-address-here...
```

## Step 3 — Get testnet GNOT from the faucet

1. Open https://faucet.gno.land in your browser.
2. Paste your `g1...` address, select **ONYX-1**, choose **300 GNOT**
   (the deploy costs ≈79.5 GNOT total; 300 leaves plenty for playing).
3. Complete the captcha and submit. Tokens arrive in seconds.

Confirm the balance landed:

```sh
gnokey query bank/balances/$ADDR -remote $RPC
# expect a non-empty ugnot balance (300 GNOT = 300000000ugnot)
```

If the balance is empty, wait a minute and re-check; the faucet is
rate-limited per address, so wait out the cooldown before re-asking.

## Step 4 — Put your address into the realm package

From the repository root:

```sh
sed -i "s/g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn/$ADDR/" realm/gnomod.toml
cat realm/gnomod.toml
# module = "gno.land/r/g1...your-address.../tavern"
```

Optional but recommended — run the test suite once with your address
in place (72 tests, all should pass):

```sh
gno test ./realm
```

## Step 5 — Simulate the deploy (no broadcast yet)

```sh
gnokey maketx addpkg \
  -pkgpath gno.land/r/$ADDR/tavern \
  -pkgdir ./realm \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -simulate only \
  -chainid onyx-1 -remote $RPC \
  $KEY
```

You will be asked for your key password. A clean simulation prints
gas figures without an error. Expected ballpark (measured locally
deploying from this repo layout): gas used ≈437.3M of 500M wanted
(`addpkg` compiles the test file too; storage is the same either
way), storage ≈784,811 bytes. If the simulation complains the gas
fee is too low, raise `-gas-fee` (e.g. `2000000ugnot`) and simulate
again — the fee is 1–2 GNOT, the storage deposit (~78.5 GNOT) is
separate and automatic.

## Step 6 — Broadcast the deploy

Same command with `-broadcast` instead of `-simulate only`:

```sh
gnokey maketx addpkg \
  -pkgpath gno.land/r/$ADDR/tavern \
  -pkgdir ./realm \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -broadcast \
  -chainid onyx-1 -remote $RPC \
  $KEY
```

Success prints `OK!`, a `TX HASH`, and `STORAGE DELTA: 784811 bytes`.
Keep the tx hash for your submission notes. (This project's actual
deploy: 2026-12-05, height 1631389, TX
`DJRl1nNaK7totdNacvtQuBkQO4wgMp1bbGp492vI9Xg=`.)

## Step 7 — Verify on gnoweb and smoke-test

Onyx holds new packages inert until a package approver enables them, so right after `addpkg` the realm page shows **"Not Yet Enabled"** — this is normal on Onyx and other hackathon entries show the same. Enablement timing is up to the approvers; poll the page (or `vm/qeval` for `tavern.Render("")` at an explicit height — it returns package-not-found until enabled). Once enabled, open:

```
https://onyx.testnets.gno.land/r/<your-address>/tavern
```

You should see the Pocha Tycoon: God of Drinking Games overview with the seasonal
leaderboard. If the page says the package is unknown after a minute,
check https://gpas.latest.testnets.gno.land for the refusal reason
(look up your exact package path).

Smoke-test one full loop from the terminal (each call asks for your
password):

```sh
# Register your tavern (180 starting coins)
gnokey maketx call -pkgpath gno.land/r/$ADDR/tavern -func Register \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast \
  -chainid onyx-1 -remote $RPC $KEY

# Buy ingredients and start an ale brew
gnokey maketx call -pkgpath gno.land/r/$ADDR/tavern -func BuyIngredients \
  -args barley -args 10 \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast \
  -chainid onyx-1 -remote $RPC $KEY
gnokey maketx call -pkgpath gno.land/r/$ADDR/tavern -func StartBrew \
  -args ale \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast \
  -chainid onyx-1 -remote $RPC $KEY
```

Then refresh your tavern page
(`https://onyx.testnets.gno.land/r/<your-address>/tavern/tavern/<your-address>`)
— coins, inventory, brewing progress, and waiting customers should
all reflect the transactions. Serve a customer with `OpenServe` +
`ResolveServe` (gas-wanted 30000000) to confirm the BOUNCE loop.

Pacing note: Onyx makes a block about every 5 seconds, so timers run
~5× slower in wall-clock than a 1 s local chain — ale brews in
30 blocks ≈ 2.5 minutes, and a serve round's 8-block window is
≈40 seconds. Plan demo narration around that.

## Step 8 — DoraHacks submission checklist

Deadline: **2026-12-18 01:00 UTC (10:00 KST)**. Requirements: realm
deployed on Onyx, public code, README, demo video.

- [ ] **Public GitHub repo**: create the repo, push this directory
      (with your address substituted in `realm/gnomod.toml`), confirm
      the repo is public and the README renders with screenshots.
- [ ] **Realm live**: gnoweb link from Step 7 opens and `Register`
      works from a fresh key.
- [ ] **Demo video**: record from `docs/demo-script.md` (register →
      brew → bounce serve → party game vs AI → open store 2 →
      leaderboard). Keep it tight; narrate the on-chain honesty model
      (block-derived outcomes, no server RNG). A full 2–3 minute
      storyboard with narration script is in the submission assets
      (`demo-video-plan.md`): it opens on the playable browser demo
      and closes with on-chain deployment proof; re-shoot the wallet
      segment after package activation.
- [ ] **Playable demo link**: the browser demo is live at
      https://muse.ai/s/sulgeimyi-sin-k-drinking-game-xuk6xnmlxlfxyt8/pGGfhe81Rau9G72NqaE3ImSWzyyNwLoRsQLjoLE81jk
      — include it in the submission so judges can play immediately,
      independent of package activation.
- [ ] **Submission form**: project name *Pocha Tycoon: God of Drinking Games*,
      description (management loop + BOUNCE + Korean party games +
      chain stores), GitHub repo link, realm link
      (`gno.land/r/<your-address>/tavern`), demo video link, team
      info.
- [ ] **Final check**: repo link opens logged-out, realm link opens,
      video plays. Submit before the deadline with buffer — do not
      leave the broadcast to the last hour.

## Realm v2 deployment plan (after v1 activation)

v2 is the security-hardening release in `realm-v2/` (see
[CHANGELOG.md](CHANGELOG.md)). It deploys **only after** the v1
package above is enabled by an approver and the Step 7 smoke test
passes live. v2 uses a new package path and needs its own approver
enablement; v1 stays untouched.

Package path: `gno.land/r/$ADDR/tavern/v2`
(`realm-v2/gnomod.toml` already carries the deploy address).

```sh
# 1. Verify the v2 test suite (73 tests, all should pass).
gno test ./realm-v2

# 2. Simulate the v2 deploy.
gnokey maketx addpkg \
  -pkgpath gno.land/r/$ADDR/tavern/v2 \
  -pkgdir ./realm-v2 \
  -gas-fee 1000000ugnot -gas-wanted 500000000 \
  -simulate only \
  -chainid onyx-1 -remote $RPC \
  $KEY

# 3. Broadcast (swap -simulate only for -broadcast), then request
#    approver enablement for the v2 path the same way as v1.
```

Client changes v2 requires (the browser demo's Adena wiring must
match before v2 goes live):

- Every chance game is commit-reveal: generate a random secret
  client-side, send `CommitOf(secret)` (exported by the realm) when
  opening, persist the secret until reveal, then reveal within 96
  blocks or the bet/ticket is forfeited.
- Serving is three calls: `OpenServe(customer, drink, commit)` →
  `SubmitServeTiming(nonce, timing)` (from the next block) →
  `SettleServe(secret)` once the entropy checkpoint exists (the
  realm panics with a wait message until then; retry after a few
  blocks). `ResolveServe`/`ResolveDuel`/`ResolveDice` no longer
  exist.
- The slot machine is gone from the realm; remove any client entry
  point. The attendance gacha is new on-chain: `DrawGacha(commit)`
  → `RevealGacha(secret)`.
- Re-simulate gas for the new call set before broadcasting player
  transactions; `addpkg` figures above are v1-measured ballparks.

`BuyItem`/GNOT payments are **not** in v2. They ship only in a later
release built on this hardened randomness, with the payment entry
point additionally requiring `cur.Previous().IsUserCall()` (see
`callerOf` in `realm-v2/tavern.gno`). Mainnet deployment must use a
fresh, never-exposed key.

## Troubleshooting

- **`expected user package path` / module errors** — Step 4 was
  skipped or `ADDR` has a typo. `realm/gnomod.toml` must read
  `gno.land/r/g1<your-address>/tavern`.
- **Out of gas on addpkg** — gas-wanted below 500M. Deploying from
  `realm/` compiles `tavern_test.gno` too and needs ≈437.3M (the
  realm's `init` also seeds the 훈민정음 dictionary).
- **"package not known" right after deploy** — normal for a few
  seconds; wait and retry. Persistent refusal: check
  https://gpas.latest.testnets.gno.land.
- **Faucet rejects the request** — per-address cooldown; wait and
  retry. Confirm you selected ONYX-1, not another network.
- **RPC unreachable from your machine** — try
  `https://rpc.latest.testnets.gno.land:443` (alias for the current
  testnet) in place of `$RPC`.
