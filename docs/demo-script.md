# Pocha Tycoon: God of Drinking Games — demo video script (≈2 minutes)

Recording notes (Onyx testnet pacing):

- Onyx produces a block about every **5 seconds**. Ale brews in
  30 blocks ≈ 2.5 min — start the brew **before** recording, or cut
  the wait. Your 6 starter ale cover the serving scenes.
- A serve round resolves in blocks H+1..H+8 ≈ a 40-second window;
  the target moves 3 positions per block, so a one-block delay still
  lands Perfect. Narrate over the resolve transaction landing.
- The two starter miners leave 60 blocks (≈5 min) after registering;
  new customers arrive every 12 blocks, so the tavern never empties.
- Pre-grind a tavern to ~600 coins and season score 100+ before
  recording if you want to open store 2 on camera (606 coins).

| Time / Scene | Screen action | Voiceover (English) | On-screen caption |
|---|---|---|---|
| **0–10s · Hook** | Open on the tavern render. Cut to a BOUNCE round resolving **Perfect**, combo counter ticking up. Title card. | “Small tavern. Big ambitions. This is Pocha Tycoon: God of Drinking Games — a tavern management game that lives entirely on Gno.land. No game server: every rule runs in the realm.” | **Tiny gnomes. Big tavern energy.**<br>Built on Gno.land |
| **10–25s · Register** | Call `Register()`. Show the fresh tavern: 180 coins, 6 ale, two miners waiting, daily quests. | “One transaction opens your tavern — 180 coins, a stocked bar, and your first customers already waiting. Everything you see is realm state, rendered by gnoweb.” | **1 · Register your tavern**<br>One tx. Open for business. |
| **25–40s · Buy + brew** | `BuyIngredients`, then `StartBrew("ale")`. Show the brewing table counting down blocks; collect a finished batch. | “Buy barley and hops, start a brew, and the chain clock does the rest. Brewing takes blocks, not server timers — collect three fresh mugs when the batch lands.” | **2 · Buy → Brew → Collect**<br>Block-height time |
| **40–65s · BOUNCE serve** | `OpenServe` on a miner, show the round (nonce, deadline block, bands), then `ResolveServe` timed to the target. Land Perfect, then two more serves; combo and milestone pop. | “Serving is a timing game. The mug bounces along the counter and the target moves three steps every block — computed from block data, so nobody can fake a score. Perfect serves chain into combos, and combo milestones pay bonus coins.” | **3 · Watch. Time. Serve.**<br>**PERFECT → COMBO!** |
| **65–85s · Party game vs AI** | Open the party-games section. Play the 31 Game against 초보 (Newbie): count up, AI replies, AI says 31. Show the win payout and 취기 meter. | “Customers also challenge you to classic Korean drinking games — for coins, not drinks. The 31 Game against an AI rival whose every move is recomputable from public block data. Take the key numbers and watch the rival walk into 31.” | **4 · Korean party games vs AI**<br>Verifiable, never hidden |
| **85–105s · Chain store** | Show the chain panel (stores, passive income, next store cost/gate). Call `OpenStore()`; render updates to 2 stores, 8 coins/day. Pan the venue tiers and customer tiers. | “Save up and your stall becomes a chain. Thirty stores, passive daily income, and richer crowds — students today, chaebols tomorrow. Beat rival shop owners in chug duels to unlock new districts.” | **5 · Grow the chain**<br>포장마차 → 루프탑 바 |
| **105–115s · Leaderboard + close** | Seasonal leaderboard with your tavern ranked. Fade to title + repo and realm links. | “Brew small. Serve big. Build the chain. Pocha Tycoon: God of Drinking Games — play it on Onyx, read every rule on-chain.” | **Pocha Tycoon: God of Drinking Games**<br>Repo: [REPO_LINK]<br>Realm: [REALM_LINK] |

B-roll if time allows: Golden Hour banner (tips ×2), a VIP serve at
3× price, the games corner (slots/dice/high-low), 훈민정음 word duel,
and the 취기 rest lockout after a losing streak.
