# FORGE — Feature Roadmap

Ideas to build one at a time. Each has a size estimate (S ≈ an afternoon, M ≈ a few days, L ≈ a week+).
Tick them off as they ship.

## ✅ Shipped — responsive and polish pass (Dec 2026)

- [x] Navigation that adapts to the screen: bottom bar on phones, an icon rail on tablets, a full sidebar on desktop and web
- [x] `ResponsiveFrame`: centers screens in a readable column on wide windows (and tells chat bubbles and sheets the column width)
- [x] `ResponsiveGrid`: stat tiles go 2×2 on phones and 1×4 on tablets
- [x] Tablets can rotate (phones stay portrait)
- [x] Respects the phone's text-size setting, within 0.9–1.2×
- [x] The same page transitions everywhere (fade-forwards on Android, web and desktop; native slide on iOS)
- [x] Smooth bouncing scroll everywhere, plus click-and-drag scrolling with a mouse
- [x] Cards lift when hovered on desktop and web; nav indicator glides between tabs

## ✅ Shipped — exercise guides, like the ones in Hevy (Dec 2026)

- [x] Animated demo for each of the 32 exercises, drawn in code: works offline, follows light/dark theme, and has a 0.5× slow-motion button
- [x] Target muscles: a front/back body map with primary and secondary muscles, plus chips; the trained muscles also glow on the demo figure
- [x] Step-by-step how-to, form cues, common mistakes, suggested tempo, difficulty, and compound vs isolation
- [x] "Your history" per exercise: sessions, best set, estimated 1RM
- [x] Exercise library (Train tab and sidebar); the picker shows thumbnails, target muscles and ⓘ for the guide
- [x] FORGE launcher icon for iOS, Android (legacy) and web, plus favicon; web title and manifest renamed to FORGE

## ✅ Shipped — H1 home exercise pack (Dec 2026)

- [x] 36 new no-equipment moves (legs, push, pull, core, cardio, full body). With push-up, plank and burpee, that makes 39 moves that need nothing at all
- [x] Each has an animated demo, target-muscle map, steps, cues, mistakes, tempo and difficulty
- [x] Demo engine upgrades:
  - IK pose solver, so planted hands and feet stay put
  - Chair, box, table and wall props
  - Tilted front view (side plank)
  - Mirrored front-view cycles (jumping jacks, arm circles)
- [x] "No equipment" filter in the library and the picker (`/library?home=1`), plus Exercise library and Home workouts tiles on the Train tab (also shown when there are no routines)

## ✅ Shipped — H2 equipment filter (Dec 2026)

- [x] "What do you have?": full gym, nothing, or any mix of dumbbells, kettlebell, resistance band, pull-up bar and jump rope. Asked in onboarding; change it from Profile or the library
- [x] 25 new moves so every choice covers real training: 11 band, 6 dumbbell, 5 kettlebell, 3 pull-up bar, all with demos and guides (bands stretch in the demo)
- [x] "My gear" filter in the library and the picker, on by default unless you have a full gym
- [x] Plans adapt: starter plans are fitted to your gear, and saved routines offer swaps with a preview, undo, or "save a copy"
- [x] The AI coach is told what equipment you have

## ✅ Shipped — coach, home programs, devices, body avatar (Dec 2026)

- [x] AI coach rebuilt: answers from your own numbers, buttons that start things, works without a key
- [x] H4: 26 home workouts and 6 multi-week plans, filtered by time, noise, focus and gear
- [x] Bluetooth heart-rate sensors, Apple Health and Health Connect (still to be tried on real devices)
- [x] Avatar drawn from real measurements, with a timeline to your goal, trained muscles and private photos

## ✅ Shipped — H3 follow-along player and new look (Dec 2026)

- [x] Full-screen guided session you can read from the floor: the whole screen is lime for get ready, black for work, pink for rest
- [x] Demo moves in time with the rep counter inside a progress ring; holds and cardio count seconds down
- [x] Automatic rest from the routine, with the next set previewed, "+15 seconds" and skip
- [x] Voice cues (get ready, 3-2-1, reps, halfway, what's next) with a mute button that is remembered; the screen stays awake
- [x] Logs each set as it ends into the same session as the set list, so you can leave, switch or resume
- [x] Phone, landscape and desktop layouts, plus keyboard control (space, left, right)
- [x] Starting a routine no longer silently overwrites one that is already running
- [x] New look: pure black, lime and pink, Barlow Condensed headlines, no gradients or glows, redrawn launcher icon

### Activity tracking (shipped)

- [x] Run, walk, hike, ride, treadmill and indoor ride, with an optional distance or time goal
- [x] Live map, distance, pace or speed, climb, calories and heart rate; lime, black and pink show ready, moving and paused
- [x] GPS cleaning: standing still adds nothing, wild readings are dropped, short signal gaps are bridged
- [x] Spoken update each kilometre, at halfway and at the goal
- [x] Saved as you go: a crash or a closed app brings the outing back, paused
- [x] Summary with route, kilometre splits, a pace chart linked to the map, and records
- [x] Counts towards streak, calories, avatar, coach and Apple Health / Health Connect
- [ ] Field test on real phones with the screen off
- [ ] Import and export GPX; Strava account sync (needs a Strava API app and a small server for its secret)
- [ ] Own map tile provider before release (openstreetmap.org is for light use only)

### One game, one set of rules (shipped)

- [x] One rank everywhere: the arena ladder. The avatar's old Rookie/Grinder titles are gone from the screens; they only pick its gear now
- [x] One hexagon medal, one progress bar, one leaderboard row and one celebration, shared by arenas, badges and rooms
- [x] Four metals for both arenas and badges: iron, steel, ember, forged
- [x] Arena tab as the front page: rank, badges, cheats, then rooms
- [x] Trophies earned shown after every workout and outing; distance earns trophies and has three badges
- [x] Rooms score only what is logged while they are open, offer targets that fit what they measure, and can be scored on distance
- [ ] Rooms across phones. They live on one device today, so a code only works on the phone that made it

## 🏠 Next big track — Home Workouts (no gym needed)

Reuses the demo engine and muscle map, so each new movement only needs poses and copy.

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| ~~H1~~ ✅ | **Home exercise pack (40+ moves)** | Squats, lunges, glute bridges, pike push-ups, diamond push-ups, dips on a chair, supermans, mountain climbers, jumping jacks, high knees, wall sit, side plank, dead bug, bird dog, Bulgarian split squats on the sofa, all with demos | M |
| ~~H2~~ ✅ | **Equipment filter** | "What do you have?": nothing / dumbbells / resistance band / pull-up bar / kettlebell. Plans and the library adapt to the answer | S |
| ~~H3~~ ✅ | **Follow-along player** | Full-screen guided session: big demo, countdown ring, rep or second counter, voice cues ("3… 2… 1… go"), "next up" preview, auto rest | M |
| ~~H4~~ ✅ | **Ready-made home programs** | 7-minute HIIT, 20-min full body, Core Crusher, Desk-worker mobility, 4-week beginner bodyweight plan, Tabata | S |
| ~~H5~~ ✅ | **Workout builder by time and space** | Pick 10 to 45 min, a focus, quiet mode (no jumping, for flats) and small-space mode; FORGE builds a balanced session from your gear, goes lighter on sore muscles, and lets you swap any move | M |
| ~~H6~~ ✅ | **Bodyweight progressions** | Four skill ladders (push-up, squat, pull-up, core) from Home workouts. Three sets at the target in one session opens the next step; clearing a hard step counts the easier ones. The workout summary shows what you unlocked | M |
| H7 | **Rep counting with the camera** | Pose estimation on the device counts push-ups and squats and flags shallow reps (pairs with AI Form Check, #9) | L |
| H8 | **Resistance band loads** | Log bands by colour/tension instead of kg; band-specific demos | S |
| H9 | **Mobility and stretching** | Morning routine, post-workout cooldown, hip and shoulder openers; hold timers on the demo | S |
| H10 | **Family / partner mode** | Two people follow the same home session and their reps sync to both profiles and the arena | M |
| H11 | **Casting and big screen** | Cast the follow-along player to a TV (its landscape layout is already done) | S |
| H12 | **Home streak quests** | "5 home sessions this week" quests that feed the trophy ladder | S |

## 🔥 Tier 1 — quick wins with high impact

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| 1 | **Rest timer Live Activity / ongoing notification** | Rest countdown on the lock screen and in the notification shade during a workout | M |
| 2 | **Plate calculator** | Tap a weight and see which plates go on each side of the bar (kg/lb, custom plate sets) | S |
| ~~3~~ ✅ | **1RM and PR detector** | Ticking a set that beats your best estimated one-rep max (Epley) plays the PR sound and pattern and names the new best; the summary lists every PR with confetti | S |
| 4 | **Barcode food scanner** | Scan a packaged food and fill in its macros from Open Food Facts | M |
| 5 | **Water quick-add widget** | One-tap +250 ml chips on Today, plus a home-screen widget | S |
| 6 | **Dark/light/auto + accent picker** | Choose which of lime or pink leads | S |
| 7 | **Skeleton loaders and empty-state art** | Shimmer placeholders instead of blank flashes | S |
| ~~8~~ ✅ | **Haptic and sound feedback** | One feedback system for the whole app: distinct vibration patterns and short tones for a set, a PR, the rest countdown and its end, logging, deleting, errors and unlocks. Sounds mix with your music; Vibration and Sounds switches in Settings | S |

## 🚀 Tier 2 — features that set FORGE apart

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| 9 | **AI Form Check** | Record a set; the AI coach checks rep tempo and range of motion from the camera (pose estimation on the device) | L |
| ~~10~~ ✅ | **Meal photo → macros** | Snap your plate; Claude names each food, estimates the portion and macros, checks them against the food list, and you adjust before logging | M |
| 11 | **Adaptive progressive overload** | The coach suggests next session's weight and reps from your RPE and recent history | M |
| 12 | **Recovery score** | A daily 0–100 score from sleep, soreness check-in, training load (ACWR) and streak; changes the plan for the day | M |
| ~~13~~ ✅ | **Avatar evolves with real data** | Avatar muscle groups grow with the volume you train for each muscle, not just body fat | M |
| 14 | **Muscle heatmap** | Body diagram coloured by sets per muscle this week; flags muscles you're neglecting | M |
| 15 | **Ghost mode** | Race your own best session: a live "ahead / behind your PR" bar during the workout | S |
| 16 | **Duo workouts** | Train live with a friend; see each other's sets in real time and finish with a shared result card | L |
| 17 | **Squad raids** | A weekly co-op boss (e.g. "Lift 50,000 kg as a squad") with a shared health bar | M |
| 18 | **Streak freeze and comeback quests** | Earn freezes; after a break, a short quest line eases you back in | S |

## 🧠 Tier 3 — smarter nutrition

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| 19 | **Smart grocery list** | Builds a shopping list from the meal plan, grouped by supermarket aisle | M |
| 20 | **Macro "fill the gap"** | "I have 40 g protein and 300 kcal left" → recipe and snack suggestions | S |
| 21 | **Carb cycling and refeed days** | Higher-carb targets on training days, lower on rest days, all automatic | S |
| 22 | **Restaurant mode** | Search chain menus; the AI estimates macros for dishes it doesn't know | M |
| 23 | **Supplement and creatine tracker** | Reminders and an adherence streak | S |
| ~~24~~ ✅ | **Indian food database** | 111 foods with realistic servings: dals, curries, biryanis, dosas, snacks, sweets and drinks | S |

## 📊 Tier 4 — insights and motivation

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| 25 | **Weekly Wrapped** | A swipeable story every Sunday: volume, PRs, best day, arena rank, shareable as an image | M |
| 26 | **Progress photo timeline** | Before/after slider with alignment guides; photos stay private on your device | M |
| 27 | **Body measurements** | Track waist, arms and chest, with trend charts | S |
| 28 | **Year in Iron** | The yearly version of Wrapped, with a GitHub-style heatmap of training days | M |
| 29 | **Goal forecasting** | "At this pace you reach 75 kg on 14 Mar", with a confidence range | S |

## 🔌 Tier 5 — platform and integrations

| # | Feature | What it does | Size |
|---|---------|--------------|------|
| 30 | **Health Connect / Apple Health sync** | Imports steps, sleep and heart rate; exports workouts | M |
| 31 | **Wear OS / watch companion** | Log sets and run the rest timer from your wrist | L |
| 32 | **Cloud backup and multi-device** | Backs up Hive data to the signed-in account | M |
| 33 | **Offline-first fonts** | Bundle Barlow and Barlow Condensed so the first launch works with no internet | S |
| 34 | **Localization (Hindi, Tamil, Malayalam…)** | Uses `intl` ARB files | M |
| 35 | **Accessibility pass** | Screen-reader labels on every chart, a reduced-motion setting, a contrast audit | M |

## Suggested order

1 → **3 (1RM/PR)** → **2 (Plate calc)** → **15 (Ghost mode)** → **14 (Muscle heatmap)** → **10 (Meal photo)** → **25 (Weekly Wrapped)** → **12 (Recovery score)** → the rest.
