<div align="center">

<img src="docs/banner.svg" alt="FORGE — You are the iron. Training is the hammer." width="100%">

<h3>You are the iron. Training is the hammer.</h3>

<p><em>A workout and nutrition app where nothing can be faked — your avatar, your rank and your rewards all come from work you actually logged.</em></p>

<p>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41-02569B?style=for-the-badge&logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.11-0175C2?style=for-the-badge&logo=dart&logoColor=white">
  <img alt="Riverpod" src="https://img.shields.io/badge/Riverpod-2.6-3f51b5?style=for-the-badge">
  <img alt="Platform" src="https://img.shields.io/badge/Android%20%C2%B7%20iOS%20%C2%B7%20Web%20%C2%B7%20Desktop-CCFF3D?style=for-the-badge&logoColor=black">
  <img alt="License" src="https://img.shields.io/badge/License-MIT-FF7A3C?style=for-the-badge">
</p>

<p>
  <a href="#-what-makes-it-different">Why</a> ·
  <a href="#-the-five-loops">Loops</a> ·
  <a href="#-getting-started">Install</a> ·
  <a href="#-architecture">Architecture</a> ·
  <a href="#-contributing">Contribute</a>
</p>

</div>

---

## 🔥 What makes it different

Most fitness apps are spreadsheets with a nice font. FORGE is built on one rule:

> **Every number in the app is downstream of something you actually did.**

There is no "add trophies" button. No manual rank. No avatar you dress up. Your
physique figure is computed from your body composition, your ladder position is
computed from your training log, and your cheat meals are minted by an engine
that only fires when a real threshold is crossed. Delete your workouts and the
whole app deflates — which is exactly the point.

---

## ⚙️ The five loops

| | Loop | What actually drives it |
|:--:|---|---|
| 🧍 | **The Avatar** | Body fat sets the waist, lean-mass index sets the shoulders, height sets the frame. Lifetime volume sets your tier and unlocks gear — headband at a 7-day streak, lifting belt at Athlete, wrist wraps at Beast. A **pump** value from your trailing week adds fullness, so the figure responds to *this week*, not just lifetime totals. |
| 🏟️ | **The Ladder** | Seven arenas: **Rookie Yard → Iron Alley → Chalk Pit → Steel Foundry → Ember Forge → Titan Colosseum → Olympus.** Trophies come from sessions, PRs, weight lifted, distance covered, streaks and protein targets — and the ladder shows the full breakdown, so the number is never opaque. Trophies can *fall*, which is what keeps the climb tense. |
| 🏅 | **Badges** | 29 badges on five shelves: showing up, strength, engine, good habits and the ladder. Iron, Steel, Ember and Forged, the same four metals the arenas use. Each unlock pays out **cheat meals**. |
| 🍕 | **Cheats** | Arena promotions pay **cheat days**. Spend a token and the day's targets loosen automatically — a meal adds 550 kcal, a day multiplies the target by 1.4. **Protein never moves.** Tokens bind to the day they're spent on, so paging back through history shows the allowance that was really in force. |
| 📅 | **The Week** | Assign routines to weekdays, Monday through Sunday. The schedule lives on the routine itself, so one edit drives the home screen *and* the reminders — there is only ever one source of truth for what you do on a Tuesday. |

---

## ✨ Features

<table>
<tr><td width="50%" valign="top">

#### Training
- Routine builder with a 100+ movement library
- Live workout logger that survives a crash mid-session
- Automatic PR detection (Epley 1RM)
- Rest timers, RPE, cardio minutes
- Weekly muscle-split balance radar

#### Nutrition
- Calorie + macro rings with training burn folded in
- Food library with per-100g macros and any serving size
- Water tracking
- Cheat-token allowances applied automatically

</td><td width="50%" valign="top">

#### Progression
- Body-composition avatar that morphs on weigh-in
- Trophy ladder with seven named arenas
- 29 badges
- Weight, body-fat and volume charts

#### Social & Coach
- Arena rooms with invite codes
- 24-hour progress stories
- Private messaging
- AI coach — with graceful offline fallback

</td></tr>
</table>

---

## 🎨 Craft

**Everything visual is drawn, not shipped.** The logo, the anatomical avatar and
all twelve cartoon display pictures are `CustomPainter`s. Twelve DP sets across
five densities would be ~60 PNGs and a megabyte that couldn't be recoloured;
instead they're crisp at any size, re-tint per arena tier, and cost nothing.

The avatar in particular is built from **anatomical landmarks** — neck, deltoid
cap, armpit, rib, waist, iliac crest — run through a Catmull-Rom smoother. The
landmark *positions* are functions of real body metrics, which is why the
silhouette changes when your body changes, rather than swapping to a new sprite.

**Light and dark are both first-class.** `AppColors` resolves its surface and
text tokens against the live brightness, set once per build at the root — that
way painters with no `BuildContext` still get the right colours. Accents stay
bright constants for *fills*; the matching `…Ink` getters deepen in light mode
to clear 4.5:1 contrast for text and icons.

---

## 🚀 Getting started

```bash
git clone https://github.com/techieRahul17/forge.git
cd forge

cp .env.example .env      # optional — add ANTHROPIC_API_KEY for the cloud coach
flutter pub get
flutter run
```

> **No API key?** No problem. The `AiClient` seam falls back to an offline rule
> engine, so every AI surface in the app still works — just deterministically.

### Google Sign-In setup

Sign-in is **optional**. Out of the box the app offers a local account and works
completely, because everything is stored on the device anyway. A Google account
adds your name and photo. In a debug build without client IDs the Google button
opens these steps instead of failing.

1. In the [Google Cloud Console](https://console.cloud.google.com/) create a
   project, then set up the **OAuth consent screen** (External is fine; add your
   own address under *Test users* while the app is in testing).
2. Under **APIs and services, Credentials**, create **two** OAuth client IDs:
   - **Android**: package name `com.gymdiet.gymdiet` and the SHA-1 of the key
     that signs the build. Both debug and release builds are signed with the
     debug key at the moment, so one SHA-1 covers both. Print it with:
     ```powershell
     cd android; .\gradlew.bat signingReport
     ```
     and copy the `SHA1` line under `Variant: debug`.
   - **Web application**: no redirect URIs needed. Android's Credential
     Manager asks for *this* ID, which is the step most people miss.
3. Put the **Web** client ID in `.env`:
   ```
   GOOGLE_SERVER_CLIENT_ID=1234567890-abcdef.apps.googleusercontent.com
   ```
4. Stop the app and run it again (`.env` is read at start, hot reload does not
   pick it up). The sign-in screen and Profile now show **Continue with Google**.

For the **web** build, also add `http://localhost:8642` (or wherever you serve
it) under *Authorized JavaScript origins* of the Web client and set
`GOOGLE_CLIENT_ID` to the same Web client ID.

If Google says the app is not recognised ("Developer console is not set up
correctly", or "Account reauth failed"), the package name or SHA-1 in the
Android client does not match the build. If you later sign release builds with
your own key, add that key's SHA-1 as well.

### Quality gates

```bash
flutter analyze          # must be clean
flutter test             # unit + domain tests
flutter build apk        # release build
```

### Publishing on Google Play

[docs/RELEASE.md](docs/RELEASE.md) covers the whole route: the permanent app ID, the upload key, keeping the AI key off the phone with a small proxy, Google sign-in for Play builds, the store listing and Data safety answers, then internal testing, alpha, beta and a staged production rollout. [docs/PRIVACY.md](docs/PRIVACY.md) is a privacy policy draft to fill in.

---

## 🏗 Architecture

```
lib/
├─ core/
│  ├─ brand/          FORGE mark + wordmark painters
│  ├─ theme/          Adaptive palette, typography, spacing
│  ├─ router/         go_router with per-tab navigation stacks
│  └─ widgets/        GdButton, GdCard, GdPill, stats primitives
├─ data/
│  ├─ models/         Pure Dart. Immutable, JSON in/out, no codegen
│  ├─ repositories/   The only layer that touches storage
│  └─ seed/           Exercise, food and routine seed data
├─ features/          One folder per feature: presentation/ + providers/
│  ├─ home · workout · diet · arena · progress
│  ├─ rewards         Ladder, badges and the cheat wallet
│  ├─ coach · social · profile · onboarding
└─ services/
   ├─ ai/             AiClient seam → Anthropic or offline coach
   ├─ avatar/         The anatomical painter + cartoon DPs
   └─ notifications/  Local reminder scheduling
```

**State** is Riverpod; repositories are the only thing that touch storage.
**Persistence** is Hive storing JSON-encoded strings — *no code generation*, so
you can add a field to a model and ship it without running `build_runner`.
Swapping to a real backend means reimplementing one class, `LocalStore`.

The reward engine is **idempotent by construction**: achievements are keyed by
id and promotions are gated on a high-water mark, so running the sync on every
rebuild cannot double-pay.

---

## 🗺 Roadmap

- [ ] Cloud sync and multi-device accounts
- [ ] Real-time arena rooms with a live backend
- [ ] Apple Health / Google Fit import
- [ ] Barcode scanning for food entry
- [ ] Wear OS companion for in-gym logging
- [ ] Progressive-overload suggestions from the coach

---

## 🤝 Contributing

Contributions are genuinely welcome. Start here:

- 📋 **[CONTRIBUTING.md](CONTRIBUTING.md)** — setup, conventions, PR checklist
- 🤗 **[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)** — how we treat each other
- 🔒 **[SECURITY.md](SECURITY.md)** — how to report a vulnerability

The house rule: **new code should read like the code already around it.** Match
the surrounding comment density, naming and idiom.

---

## 📄 License

Released under the [MIT License](LICENSE).

---

<div align="center">

## 👤 Author

<a href="https://github.com/techieRahul17">
  <img src="https://github.com/techieRahul17.png" width="120" height="120" alt="Rahul V S">
</a>

### Rahul V S

**[@techieRahul17](https://github.com/techieRahul17)**

<p>
  <a href="https://github.com/techieRahul17">
    <img alt="GitHub" src="https://img.shields.io/badge/GitHub-techieRahul17-181717?style=for-the-badge&logo=github&logoColor=white">
  </a>
</p>

<br>

<sub>If FORGE helped you show up on a day you didn't want to — star the repo. ⭐</sub>

<br><br>

<strong>You are the iron. Training is the hammer.</strong>

<sub>Built with Flutter 🔨</sub>

</div>

### Offcampus Code - F4W4NQ
