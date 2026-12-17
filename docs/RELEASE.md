# Releasing FORGE on Google Play

From your laptop to the Play Store, in order: internal test, closed test (alpha), open test (beta), then production. Do the steps in this order; several of them can't be undone later.

Commands are for PowerShell in the VS Code terminal, run from `D:\gymdiet`.

---

## 0. Checklist before you start

- [ ] A Google Play developer account (step 6). It costs US$25 once, and identity checks can take a few days, so start it now.
- [ ] The app ID decided (step 1). It can never change after the first upload.
- [ ] An upload key made and backed up (step 2).
- [ ] The AI proxy deployed, with no API key in `.env` (step 3).
- [ ] A privacy policy online (step 7). `docs/PRIVACY.md` is a draft to start from.
- [ ] 12 or more people ready to test for two weeks (step 9).

---

## 1. Decide the app ID (permanent)

Play identifies the app by its ID, currently `com.gymdiet.gymdiet`. Once you upload a build, that ID is yours forever and can't change. If you'd rather have something like `com.yourname.forge`, change it **now**:

1. In `android/app/build.gradle.kts`, set both `namespace` and `applicationId` to the new ID.
2. Move `android/app/src/main/kotlin/com/gymdiet/gymdiet/MainActivity.kt` into folders that match the new ID (for example `kotlin/com/yourname/forge/`), and change its first line to `package com.yourname.forge`.
3. In Google Cloud, create the Android OAuth client for the new ID (step 4).
4. Run `flutter clean`, then build again.

Keeping `com.gymdiet.gymdiet` is fine too. People only ever see the name "FORGE".

---

## 2. Create your upload key

Play only accepts builds signed with your own key. You keep the **upload key**; Google keeps the key that signs what users download ("Play App Signing", which is on by default for new apps). If you lose the upload key, Play support can reset it, but that takes days, so back it up.

1. Make a folder outside the project, for example `D:\keys`, and create the key there. It asks for a password (twice) and your name. Use a strong password and save it in a password manager.

```powershell
keytool -genkey -v -keystore D:\keys\forge-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

   If `keytool` is not found, use the copy that comes with Android Studio:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore D:\keys\forge-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

2. Create `android\key.properties` (it is gitignored, so it never gets committed) with:

```
storePassword=the password you chose
keyPassword=the password you chose
keyAlias=upload
storeFile=D:/keys/forge-upload.jks
```

3. Back up `forge-upload.jks` and the password somewhere other than this laptop, such as a private cloud drive.

From now on, release builds are signed with this key automatically. Without `key.properties` they fall back to the debug key, which is fine on your own phone but rejected by Play.

---

## 3. Keep the AI key off the phone

`.env` is packed inside the app. Any key in it can be read by anyone who downloads FORGE, and they could run up your bill. So for anything you publish, Claude is called through a tiny proxy that holds the key on a server.

**Deploy the proxy (Cloudflare Workers, free tier):**

1. Sign up at dash.cloudflare.com and go to **Workers & Pages → Create → Create Worker**. Name it `forge-ai` and select **Deploy**.
2. Select **Edit code**, replace everything with the code below, then select **Deploy**.

```js
// FORGE AI proxy: adds the Anthropic key on the server, so the app never has it.
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method !== 'POST' || url.pathname !== '/v1/messages') {
      return new Response('Not found', { status: 404 });
    }
    // Meal photos are about 0.3 MB; anything far bigger is not from the app.
    if (Number(request.headers.get('content-length') || 0) > 6_000_000) {
      return new Response('Too large', { status: 413 });
    }
    const headers = new Headers({
      'content-type': 'application/json',
      'x-api-key': env.ANTHROPIC_API_KEY,
      'anthropic-version': request.headers.get('anthropic-version') || '2023-06-01',
    });
    const beta = request.headers.get('anthropic-beta');
    if (beta) headers.set('anthropic-beta', beta);
    return fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers,
      body: request.body,
    });
  },
};
```

3. In the Worker, go to **Settings → Variables and Secrets → Add**. Choose type **Secret**, name it `ANTHROPIC_API_KEY`, and paste your key from console.anthropic.com.
4. Still in Cloudflare, go to **Security → WAF → Rate limiting rules** and add a rule for your worker's address, such as 30 requests per minute per IP. This stops one person from draining your credit.
5. In console.anthropic.com, go to **Settings → Limits** and set a monthly spend limit you're comfortable with.
6. In `.env`, set `AI_BASE_URL` to the worker's address and leave `ANTHROPIC_API_KEY` empty:

```
ANTHROPIC_API_KEY=
AI_BASE_URL=https://forge-ai.your-name.workers.dev
ANTHROPIC_MODEL=claude-opus-5-5
```

**Cost:** a meal photo costs roughly a few US cents with Claude Opus 5.5. Setting `ANTHROPIC_MODEL=claude-sonnet-5-5` costs about half that and still reads plates well. Watch the usage page during the alpha before you decide.

Without either setting, the app still works: the coach runs offline, and photo logging says it's off and offers search instead.

---

## 4. Google sign-in for the Play version

Play re-signs your app with Google's key, which has a **different SHA-1** from your laptop's. Google sign-in only works for SHA-1s registered in Google Cloud, so you need one Android OAuth client for each:

1. **For your own debug and test builds:** the SHA-1 from `cd android; .\gradlew.bat signingReport` (see the README).
2. **For builds from Play:** after your first upload (step 8), open Play Console → your app → **Test and release → App integrity → App signing**. Copy the **App signing key certificate SHA-1**.
3. In Google Cloud Console → **APIs & Services → Credentials → Create credentials → OAuth client ID → Android**, enter your app ID and the SHA-1 from Play. Create one more client with your upload key's SHA-1 too, so builds you sideload also work:

```powershell
keytool -list -v -keystore D:\keys\forge-upload.jks -alias upload
```

4. **OAuth consent screen:** set the app name, support email, privacy policy link (step 7) and app logo, then **Publish app** so people outside your test-users list can sign in.

Your Web client ID (`GOOGLE_SERVER_CLIENT_ID` in `.env`) stays the same.

---

## 5. Version numbers

Line 22 of `pubspec.yaml` reads `version: 1.0.0+1`:

- `1.0.0` is what users see. Raise it when you release something new, for example `1.1.0`.
- `+1` is the build number. **Every upload to Play needs a higher number than the last**, even for tests: `+2`, `+3` and so on.

Before every upload, raise the `+` number.

---

## 6. Play Console account

1. Go to play.google.com/console, sign up and pay the US$25 one-time fee.
2. Choose **Personal** (just you) or **Organization** (a registered business, which needs a D-U-N-S number).
3. Complete identity verification. It can take a few days.
4. **Personal accounts:** before you can publish to production, Google requires a closed test with **at least 12 testers opted in for 14 days in a row**. Play Console shows your progress, and the alpha in step 9 covers it.

Then select **Create app**: name **FORGE**, type **App**, **Free**. Accept the declarations.

---

## 7. Store listing and app content

### Privacy policy (required)

Fitness apps that use location, health data and photos need a public privacy policy.

1. Read `docs/PRIVACY.md`, fill in the placeholders and check that every statement is true for your build.
2. Put it online. The simplest way is a public GitHub repo with **Settings → Pages** turned on, or a Google Doc shared as "anyone with the link".
3. Paste the link in Play Console → **Policy and programs → App content → Privacy policy**, and on the Google OAuth consent screen.

### App content forms (Policy and programs → App content)

| Form | What to answer for FORGE |
|---|---|
| Ads | No ads |
| App access | All features work without an account (guest mode). If a tester needs a login, say "no login required". |
| Content rating | Fill in the questionnaire. Category: Health & Fitness. No violence or gambling. It usually comes out as Everyone or 3+. |
| Target audience | 18 and over, or 16 and over. Don't select children's age groups; that triggers the Families policy. |
| News app | No |
| Health apps | Declare it as a fitness and wellness app. It is not a medical device. |
| Health Connect | Explain each permission: steps, sleep and heart rate are read to show today's activity and recovery; exercise, distance and calories are written so workouts appear in other health apps. |
| Foreground service | Location: live GPS tracking of runs, rides and walks that the user starts. Google asks for a short screen recording of starting a run. Record it on your phone. |
| Data safety | See below. |
| Government apps, financial features | No |

### Data safety form

Answer from what the app really does. This matches the current code:

- **Location (precise):** collected for app functionality (route tracking). Kept on the device and not shared. Users can choose not to use it.
- **Health and fitness:** workouts, body measurements, food logs, steps and heart rate are stored on the device. When someone asks the coach a question, a summary of them goes to the AI service, so declare health and fitness info as collected, for app functionality.
- **Photos:** meal photos are sent to the AI service to estimate calories. Declare them as collected, for app functionality. Don't tick "processed ephemerally", because the AI provider may keep requests for a while for safety monitoring. A service that only processes data for you counts as a service provider, not as sharing. Face and body photos for the avatar stay on the device.
- **Personal info:** the first name goes to the AI service with coach questions. Email and name come from Google sign-in, if used, and stay on the device. Declare name as collected, for app functionality.
- **App activity / in-app messages:** coach chats are sent to the AI service to answer them. Collected, for app functionality.
- Data is encrypted in transit (HTTPS): **Yes**.
- Users can delete their data: **Yes**. Clearing the app's data or uninstalling deletes it. Deleting a story or the face photo is also in the app.

### Store listing (Grow users → Store presence → Main store listing)

- **App name:** FORGE: Gym, Diet and Coach (up to 30 characters)
- **Short description** (up to 80 characters): `Train, eat and compete. Snap meals for calories, follow workouts, level up.`
- **Full description:** a draft is at the end of this file.
- **App icon:** 512 × 512 PNG.
- **Feature graphic:** 1024 × 500 PNG, black with the FORGE wordmark and one phone screenshot.
- **Phone screenshots:** 2 to 8, portrait. Good picks: Today, a workout demo, meal photo results, the skill ladders, an avatar, the Arena.
- **Category:** Health & Fitness. Add your contact email.

To take clean screenshots, use a phone or the emulator with demo data and capture with the phone's own screenshot button.

---

## 8. Build and upload

```powershell
flutter clean
```

```powershell
flutter build appbundle --release
```

The file to upload is `build\app\outputs\bundle\release\app-release.aab`.

To install the same build on your own phone first:

```powershell
flutter build apk --release
```

```powershell
flutter install --release
```

---

## 9. Internal test, then alpha (closed test)

**Internal testing** (Test and release → Testing → Internal testing) goes out within minutes with almost no review, to up to 100 people you add by email. Use it for yourself and one or two friends first, to check the Play build installs, signs in and reads photos.

1. Create a release and upload the `.aab`. Release notes can be short, such as "First test build".
2. Under **Testers**, create an email list, add the addresses, then copy the **opt-in link** and send it. Testers open it on their phone, accept, and install from Play.

**Closed testing, the alpha** (Testing → Closed testing → Create track, name it "Alpha"):

1. Add at least 12 testers. A Google Group is easiest: everyone who joins the group gets access.
2. Upload the same or a newer `.aab` (with a higher `+` number) and send it for review. The first review can take a few days.
3. Keep at least 12 testers opted in for **14 days in a row**, and ask them to actually use the app.
4. Collect feedback with a short Google Form linked in your opt-in message, and watch **Quality → Android vitals** for crashes and ANRs.

**What to ask alpha testers to try:**

- [ ] Onboarding: name, body, how you look (selfie and colours), goal, gear, plan.
- [ ] Snap a meal three times: a home meal, something packaged, and a restaurant plate. Are the calories close? Correct a portion and log it.
- [ ] Search and log a food. Water. Check that the day's totals add up.
- [ ] Start a workout, follow along with the demos, finish it, and check the summary and trophies.
- [ ] Skill ladders: log a set that clears a step.
- [ ] Track a 10-minute walk with the screen off. Is the route and distance right?
- [ ] Connect a watch or heart-rate strap if they have one.
- [ ] Post a story with each background, share it to WhatsApp, delete it.
- [ ] Google sign-in, and linking Google from guest mode.
- [ ] Reminders arrive. Airplane mode: what still works, and are the messages clear?
- [ ] Anything confusing, ugly, slow or broken, with a screenshot.

Fix what they find, raise the build number, upload again. Testers get updates automatically.

---

## 10. Beta (open test)

When the alpha has no crashes and your 14 days are done:

1. Open **Testing → Open testing**, upload the latest build, and set the countries.
2. Anyone can then join from your Play listing or a link. Share it with your gym, college groups and social media.
3. Watch reviews (they're private during testing), Android vitals, and your Anthropic usage and costs.
4. Run it for 2 to 4 weeks, or until a week passes with no new serious bugs.

Personal accounts then apply for production access from the Play Console **Dashboard**. Google asks a few questions about your testing; answer them from what you actually ran.

---

## 11. Production release

1. Open **Production → Create new release**, and choose **Promote release** from your open test (or upload the latest build).
2. Use a **staged rollout**: start at 10–20% of users, watch crashes and reviews for 2 or 3 days, then raise it to 50% and then 100%.
3. Review usually takes from a few hours to a few days.

**After launch:**

- Reply to reviews, especially bad ones, and say what you fixed.
- For every update: raise the version, build, upload to internal testing, try it yourself, then promote it to production.
- Check Android vitals weekly. Keep the crash rate under about 1%.

---

## 12. Final pre-launch checklist

- [ ] `flutter test` passes, and `dart analyze` shows no issues.
- [ ] Built with `key.properties` present (signed with your upload key).
- [ ] `.env` has `AI_BASE_URL` set and **no** `ANTHROPIC_API_KEY`.
- [ ] `MAP_TILES_URL` set to your own tile provider. The free OpenStreetMap tiles are for light use only.
- [ ] Google sign-in works from the Play-installed build (Play's SHA-1 registered).
- [ ] Privacy policy online and linked in Play Console and on the OAuth consent screen.
- [ ] All App content forms are green.
- [ ] Store listing has the icon, feature graphic, screenshots and description.
- [ ] Version raised.

---

## Appendix: full description draft

> **FORGE: train, eat and compete.**
>
> Snap a photo of your plate and FORGE finds each food, estimates the portion and works out calories, protein, carbs and fat. Check it, adjust it, log it. Indian home food included: dal, roti, biryani, dosa and more.
>
> **Train with a coach in your pocket**
> • Nearly 100 exercises, each with an animated demo that shows the muscles working
> • Follow-along workouts with voice cues and rest timers
> • Home workouts and plans for any space, gym or no gym
> • Skill ladders from knee push-ups to one-arm push-ups, squats to pistols
> • An AI coach that knows your training and diet
>
> **Track everything**
> • Runs, rides and walks on a live map
> • Watches and heart-rate straps, plus Health Connect
> • Weight, body fat and an avatar that changes as you do
>
> **Stay motivated**
> • Streaks, trophies and arenas to climb
> • Challenges with friends
> • Stories you can share to any app
>
> Your data stays on your phone. No ads.
