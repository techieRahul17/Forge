# FORGE

**Train. Eat. Compete. Forge yourself.**

Workout and nutrition tracking with an AI coach, a trophy ladder, and an avatar
that changes shape as your body does.

## The loops

| Loop | What drives it |
| --- | --- |
| **Avatar** | Body fat, lean mass and height set the silhouette; lifetime volume sets the tier and unlocks gear (headband → belt → wrist wraps); the trailing week adds "pump". It changes because *you* changed. |
| **Ladder** | Seven arenas from Rookie Yard to Olympus. Trophies come only from logged training and nutrition, never from a button. Promotions pay out **cheat days**. |
| **Badges** | 26 achievements across consistency, tonnage, records and nutrition. Each unlock pays out **cheat meals**. |
| **Cheats** | Spend a token and the day's calorie target loosens automatically — a meal adds 550 kcal, a day multiplies the target by 1.4. Protein never moves. |
| **Week** | Assign routines to weekdays. The schedule lives on the routine itself, so it drives the home screen and the reminders too. |

## Architecture

- **State** — Riverpod. Repositories are the only thing that touch storage.
- **Storage** — Hive, JSON-encoded strings, no code generation. Add a field to a
  model and ship it.
- **AI** — `AiClient` is a seam. With no `ANTHROPIC_API_KEY` in `.env` the
  offline rule engine takes over and every AI surface still works.
- **Art** — the logo, the avatar and the twelve cartoon display pictures are all
  `CustomPainter`s, not bitmaps. Crisp at any size, recolourable per arena tier,
  and zero asset weight.

## Theming

Light and dark are both first-class. `AppColors` resolves its surface and text
tokens against the live brightness, which the root widget sets each build — that
way painters with no `BuildContext` still get the right colours. Accents stay
bright constants for *fills*; use the matching `…Ink` getter for text and icons,
which deepens in light mode to clear 4.5:1 contrast.

## Running

```bash
cp .env.example .env    # optional — add ANTHROPIC_API_KEY for the cloud coach
flutter pub get
flutter run
```

```bash
flutter analyze
flutter test
```

> The Dart package is still named `gymdiet`. That is only an import prefix;
> renaming it would churn every import for no user-visible gain. The Hive box
> name is unchanged too, so existing installs keep their data.
