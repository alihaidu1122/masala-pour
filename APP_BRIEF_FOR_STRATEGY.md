# Masala Pour — Complete App Brief (for SEO / Revenue / Strategy Discussion)

Use this document as context when discussing ASO/SEO, monetization, positioning, and launch planning (e.g. with ChatGPT). It reflects the **current codebase and product state**, not future wishes unless marked as planned.

---

## 1. Identity & positioning

| Field | Value |
| --- | --- |
| **Consumer name** | Masala Pour |
| **Tagline** | Spice Color Puzzle |
| **Internal / pubspec name** | `masala_sort` (legacy) |
| **Package / Bundle ID** | `com.masalapour.app` |
| **Category** | Casual puzzle / color-sort (Water Sort–style) |
| **Theme / USP** | Spice jars & masala powders instead of generic water tubes — South Asian / bazaar flavor with named spices |
| **Tone** | Cozy casual, glossy candy-game UI, purple-magenta brand world matching the pouring-jars app icon |
| **Version** | `1.0.0+1` (not store-live yet as of this brief) |
| **Platforms** | Flutter → Android (primary push), iOS (same codebase), also builds for web/macOS/Windows (not primary store targets) |

### One-line pitch
A relaxing spice-jar pouring puzzle: sort colored masalas into pure jars across **300 levels**, a **daily challenge**, helpers via **optional rewarded ads or coins**, and cloud backup so progress survives reinstall.

### Positioning vs clones
- Genre: saturated “water sort / color sort” market.
- Differentiation: **Masala / spice-jar branding**, named spices, chapter “markets,” warm/spicy visual language (currently purple-glow UI + spice layers).
- Monetization stance: **no forced interstitials by default** — ads only when the player opts in for helpers/coins (friendlier retention, lower short-term ad RPM than interstitial-heavy clones).

---

## 2. Repositories & accounts

| Item | Detail |
| --- | --- |
| **Primary GitHub** | https://github.com/alihaidu1122/masala-pour |
| **Older mirror** | https://github.com/alihaidu1122/sortgame |
| **Firebase project** | `masala-pour-game` |
| **Firebase Auth** | Anonymous (for cloud save) |
| **Firestore** | `players/{sha256(deviceId)}` cloud backup |
| **AdMob** | Android production App ID + Rewarded Coins / Hint units wired; debug uses Google test rewarded unit |
| **IAP product id** | `remove_ads` (non-consumable) — **UI currently hidden** because forced ads are off |

---

## 3. Core gameplay

### Loop
1. Player sees jars filled with layered spice colors (capacity typically **4 layers**).
2. Tap (or drag) a jar → pour top contiguous same-color stack into a legal target.
3. Goal: every non-empty jar is a single solid spice color (or empty).
4. Win → stars based on moves vs par → next level / rewards.
5. Helpers when stuck: **Undo**, **+1 empty jar**, **Skip level** (via rewarded ad and/or coins).

### Content
- **300 campaign levels** in `assets/levels/levels_001_300.json` (deterministic generator + hand-tuned early levels).
- Difficulty bands roughly: early handcrafted, then generated bands through level 300.
- **12 chapters** × **25 levels** (chapter themes cycle), e.g. Saffron Street, Chili Bazaar, Cardamom Gardens, Turmeric Palace, Indigo Night, Rose Courtyard, Mint Harbor, Cinnamon Desert, Lavender Fields, Pepper Peaks, Golden Souk, Royal Masala.
- **Daily Challenge**: date-seeded level that changes each local day.
- **Stars** per level; level select shows progress / locks.
- **BFS solver** used in tooling/generation for solvability; gameplay is pure client logic.

### Spices (10 colors, color-blind symbols)
Turmeric, Chili, Cardamom, Saffron, Rose, Butterfly Pea, Mint, Lavender, Cinnamon, Salt — each with a distinct symbol for accessibility.

### Controls & UX
- Tap-to-select / tap-to-pour and drag-and-drop pour.
- Pour animation: lift → arc over → tilt + liquid stream + layer transfer preview.
- Settings: sound, music, haptics, color-blind mode, fast animations.
- Tutorial on level 1.
- Portrait-only.

---

## 4. Features map (screens)

| Screen / system | What it does |
| --- | --- |
| Splash | Brand load → home |
| Home | Play / continue, level select, daily, settings, shop; coin balance; daily login gift |
| Level select | 300-level grid with stars / chapters |
| Game | Flame board + HUD (undo, restart, +jar, settings) |
| Daily | Today’s challenge + recent calendar |
| Shop | Coins, “free coins” rewarded ad, coin prices for helpers; **Remove Ads purchase hidden** for now |
| Settings | Audio, haptics, accessibility, privacy entry points |
| Wallet / rewards | Soft currency (coins), daily login claim, chapter chests (earn path) |
| Cloud save | Restore on launch (timeout ~4s), upload after local changes |

---

## 5. Tech stack

| Layer | Choice |
| --- | --- |
| UI / app | Flutter, Material 3 |
| State | Riverpod 3 (`Notifier`) |
| Game render | Flame |
| Audio | flame_audio |
| Local save | shared_preferences |
| Ads | google_mobile_ads + UMP consent service |
| IAP | in_app_purchase (`remove_ads`) |
| Cloud | firebase_core, firebase_auth, cloud_firestore |
| Device ID | Android `ANDROID_ID` channel; iOS Keychain-stable id |
| Logic | Pure Dart board/rules/solver (testable, no Flame in logic) |

### Architecture notes
- Game rules live in `lib/game/logic` + controller; Flame only animates.
- Analytics / Remote Config currently have **local stub services**; full Firebase Analytics/Crashlytics/Remote Config still optional (documented in `FIREBASE_SETUP.md`).
- Ad interstitials coded but **`interstitialsEnabled = false`**.

---

## 6. Monetization (current design)

### Active
1. **Rewarded video (opt-in)**  
   Placements: `undo`, `extra_jar`, `skip`, `free_coins`.  
   Player chooses to watch; no reward if ad fails.
2. **Soft currency (coins)**  
   Earn: level wins, daily rewards, chapter chests, free-coins ad.  
   Spend: same helpers (prices in `RewardRules`).

### Built but soft-disabled / incomplete
3. **Remove Ads IAP** (`remove_ads`, non-consumable)  
   Implemented in `PurchaseService`, but Shop hides it because forced ads are off.  
   Original intent (store draft): remove interstitials only; helpers stay free via ads.
4. **Interstitials**  
   Policy knobs exist (start level 10, every 3 levels, min 90s) but master switch is **off**.

### Not in product
- No auto-renewable subscriptions.
- No battle pass / gacha.
- No pay-to-win power that skips skill entirely beyond optional Skip (ad/coins).

### Revenue plan angles to discuss with ChatGPT
- **Hybrid A**: Keep rewarded-only + coins (brand-friendly, higher retention; lower ARPDAU unless scale is huge).
- **Hybrid B**: Re-enable light interstitials after level 10 + sell Remove Ads (classic water-sort ARPDAU).
- **Hybrid C**: Coin packs IAP (not coded yet) + rewarded economy.
- **Geo / consent**: UMP for EU/UK; eCPM varies heavily by country.
- **Benchmark genre**: Water-sort clones often live on rewarded + interstitial + $2–5 remove-ads; expect competition on UA keywords.

### Current AdMob status
- Android production App ID + Rewarded Coins / Hint units wired in `ads_config.dart` and AndroidManifest.
- Debug/profile: Google test rewarded unit. Release: production coins + hint units.
- Remaining: iOS AdMob App ID (Info.plist still sample), Play Data safety Advertising ID, optional test-device list for closed testing.

---

## 7. Retention & live-ops hooks

| Hook | Status |
| --- | --- |
| 300-level campaign | Shipped in content |
| Daily challenge | Shipped |
| Daily login reward | Shipped (wallet) |
| Chapter themes / chests | Shipped (theming + earn path) |
| Cloud backup across reinstall | Shipped (needs Firebase Auth+Firestore enabled in console) |
| Push notifications / events | Not implemented |
| Seasonal themes / new packs | Not implemented (easy brand extension) |
| Social / share / friends | Not implemented |

---

## 8. ASO / SEO (store discovery) — draft assets & keywords

### Working store copy (from `STORE_LISTING.md`, update name to Masala Pour)
- **Title (≤30):** `Masala Pour: Color Puzzle` (or `Masala Pour: Spice Sort`)
- **Short (≤80):** Sort spice jars by color. Relaxing puzzles, 300 levels, daily challenge.
- **Keywords / phrases:** color sort, water sort, puzzle, spice, jar, masala, pour, casual, brain, daily challenge, offline, sorting game, tube sort, color puzzle
- **Long-tail angles:** “spice sorting game”, “masala jar puzzle”, “water sort alternative”, “relaxing color pour”

### Visual ASO
- App icon: glossy two-jar pour on purple glow (current launcher asset).
- Logo wordmark: “Masala Pour” with jar as the O (transparent PNG).
- Screenshot plan: home, mid-pour, HUD helpers, win/stars, level select, daily, settings (color-blind), shop/coins.

### ASO discussion prompts for ChatGPT
- Title keyword order (brand-first vs keyword-first).
- Localization (EN + Hindi / Urdu / Arabic / Turkish / Brazilian PT for casual puzzles).
- Competitor keyword gaps vs top water-sort apps.
- Custom product page / experiments (Play) and Custom Product Pages (iOS).
- Whether “offline” and “no forced ads” should be headline differentiators.

---

## 9. Privacy, compliance & data

| Topic | Detail |
| --- | --- |
| Audience | Target **13+**; do **not** enroll Designed for Families / kids |
| Ads | AdMob + UMP consent |
| Progress | Local prefs + optional Firestore backup |
| Device ID | Hashed for backup key only (declare Device or other IDs in Play Data safety) |
| Analytics / Crashlytics | Planned via Firebase; stubs today |
| Privacy policy | **Required** before store — not yet hosted URL in brief |
| IAP | One-time remove-ads when re-enabled (no subscriptions → no Apple EULA-for-subs rule unless you add subs) |

---

## 10. Launch readiness (honest status)

### Done
- Playable 300-level game + daily + shop/coins economy
- Package id `com.masalapour.app`
- Firebase config files in repo; cloud backup code
- App icon + UI art pipeline
- GitHub: masala-pour repo
- Release checklist / store listing drafts exist

### Before Play / App Store production
1. ~~Production AdMob Android IDs~~ (done). Still need iOS App ID in Info.plist if shipping iOS.
2. Host privacy policy; link in-app + consoles (done — confirm Play Data safety form)
3. Play signing + `flutter build appbundle --release`  
4. Create IAP `remove_ads` only if you re-enable paid remove-ads  
5. Enable Firebase Anonymous Auth + Firestore + publish `firestore.rules`  
6. Data safety / content rating / 13+  
7. Closed testing (Play often wants 12+ testers × 14 days)  
8. Real-device QA of pours, rewarded grants, daily reset, cloud restore  
9. Decide final monetization: rewarded-only vs + interstitials + remove-ads  

---

## 11. Brand & visual system (for creatives / SEO landing pages)

- **Name:** Masala Pour  
- **World:** Spice markets / jars / powder pour  
- **UI:** Dark purple–magenta radial backgrounds, green CTAs, saffron gold accents  
- **Icon:** Two glass jars, multi-color powder pour, purple glow, sparkles  
- **Avoid:** Looking like a pure “Water Sort” clone in screenshots — lead with spice jars and masala colors  

---

## 12. Suggested questions to ask ChatGPT with this brief

1. Best ASO title + subtitle for US / India / MENA / LATAM.  
2. Revenue model recommendation for months 1–3 vs 3–12 given rewarded-only vs interstitial hybrid.  
3. UA channels (ASA, UAC, influencer) and creative angles for spice-sort USP.  
4. Pricing for remove-ads and optional coin packs by geo.  
5. Keyword set and localization priority list.  
6. Roadmap: seasons, new spice packs, difficulty events without killing the chill brand.  
7. Risk: genre saturation — how to stay discoverable after month 1.  

---

## 13. Quick facts cheat-sheet

```
Name: Masala Pour
Package: com.masalapour.app
Genre: Color / water-sort puzzle (spice themed)
Levels: 300 + daily
Engine: Flutter + Flame + Riverpod
Monetization now: Opt-in rewarded ads + soft coins
Monetization ready later: remove_ads IAP, optional interstitials
Cloud: Firebase anonymous + Firestore backup
Ads live revenue: Android production units wired; validate fill on a release build / test device
Repos: https://github.com/alihaidu1122/masala-pour
Firebase: masala-pour-game
No subscriptions in this app
```

---

*Generated from the Masala Pour / watergame project state for strategy discussions. Update AdMob, store URLs, and live metrics after launch.*
