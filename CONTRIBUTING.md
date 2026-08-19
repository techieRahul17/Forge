<div align="center">

<img src="docs/banner.svg" alt="FORGE" width="100%">

# Contributing to FORGE

*You are the iron. Training is the hammer.*

</div>

---

Thanks for being here. FORGE is a Flutter app with a strong opinion about one
thing, and understanding that opinion is most of what you need to contribute
well:

> **Every number in the app is downstream of something the user actually did.**

If a change would let someone award themselves a trophy, unlock a badge without
earning it, or make the avatar look better than their training justifies — that
change is not a feature, it's a bug. Keep the loops honest.

## Table of contents

- [Ways to help](#ways-to-help)
- [Getting set up](#getting-set-up)
- [Project layout](#project-layout)
- [Coding conventions](#coding-conventions)
- [Working with the visual layer](#working-with-the-visual-layer)
- [Theming rules](#theming-rules)
- [Commits and pull requests](#commits-and-pull-requests)
- [Reporting bugs](#reporting-bugs)

---

## Ways to help

You don't need to write Dart to be useful:

| Contribution | Where to start |
|---|---|
| 🐛 **Bug reports** | [Open an issue](https://github.com/techieRahul17/forge/issues) with steps to reproduce |
| 💡 **Feature ideas** | Open a discussion first — especially for anything touching the reward loops |
| 📖 **Docs** | Typos, unclear explanations, missing context |
| 🎨 **Design** | Painter improvements, palette fixes, light-mode contrast issues |
| 🍎 **Data** | Exercise and food seed entries (MET values, per-100g macros) |
| 🌍 **Accessibility** | Contrast, semantics labels, text scaling |

## Getting set up

```bash
git clone https://github.com/techieRahul17/forge.git
cd forge

cp .env.example .env      # optional — the app runs fine without a key
flutter pub get
flutter run
```

Before you push, these must all pass:

```bash
flutter analyze           # must be completely clean, warnings included
flutter test
```

**On the `.env` file:** it is gitignored and must stay that way. Never commit a
real API key. The app is designed to work without one — `AiClient` falls back to
an offline rule engine — so if a feature you're adding *requires* a key to be
testable, that's a design smell worth raising in the PR.

## Project layout

```
lib/
├─ core/         Brand, theme, router, shared widgets
├─ data/         Models, repositories, seed data
├─ features/     One folder per feature: presentation/ + providers/
└─ services/     AI, avatar painting, notifications
```

Two boundaries matter:

1. **Only repositories touch storage.** A widget or provider that reaches into
   `LocalStore` directly is a bug. It also means swapping to a real backend is
   a change to one class, not a hundred.
2. **Models are pure Dart.** No Flutter imports in `data/models/` unless the
   model genuinely describes something visual (`arena_tier.dart` carries colours
   and icons, and that's the deliberate exception).

## Coding conventions

**Match the code around you.** This is the single most important rule. The
codebase has a consistent voice — comment density, naming, how switch
expressions are formatted — and a PR that reads differently costs more to review
than it saves.

- **Comments explain _why_, not _what_.** `// increment counter` is noise.
  `// The first entry for a lift is a baseline, not a record.` is the reason
  someone won't "fix" your code next year.
- **No code generation.** Models are hand-written JSON in/out on purpose, so you
  can add a field and ship it. Don't introduce `build_runner`.
- **Immutable models**, mutated through `copyWith`, so Riverpod can diff cheaply.
- **Use the spacing and radius scales** (`Gap`, `Radii`) rather than magic
  numbers, so density stays consistent when screens compose from features.
- **Use the shared widgets** — `GdButton`, `GdCard`, `GdPill`. If you find
  yourself building a bespoke pill on a `GestureDetector`, use `GdPill` instead;
  six screens once had their own copy and none of them had a ripple or a haptic.

## Working with the visual layer

The logo, the avatar and the cartoon DPs are `CustomPainter`s, not assets. If
you're extending them:

- **Keep the normalised coordinate space.** The avatar works in units of 1/100th
  of the figure's height, so the same painter serves a 26px chip and a
  full-screen hero.
- **Drive shape from data, not from constants.** A landmark position should be a
  function of a real metric wherever it plausibly can be. That's what makes the
  figure honest.
- **Implement `shouldRepaint` properly.** These painters run inside animated
  builders; a sloppy `=> true` repaints every frame.
- **Check both themes and small sizes.** Detail that reads at 320px turns to
  mush at 26px — that's what the `detail` flag is for.

## Theming rules

Light mode is not an afterthought here, and there is one rule that keeps it
working:

> **Bright accents are for _fills_. Use the `…Ink` variant for text and icons.**

`AppColors.volt` on a button background is correct. `AppColors.volt` as text
colour on the page background is unreadable in light mode — use
`AppColors.voltInk`, which deepens to clear 4.5:1 contrast. For a dynamic accent,
`AppColors.ink(accent)` does the same thing.

Surface and text tokens (`surface`, `stroke`, `textHi`…) are already adaptive —
just use them. They resolve against the brightness set once per build at the app
root, which is what lets context-free painters get the right colours.

## Commits and pull requests

**Commits** — imperative mood, one logical change:

```
Fix ripple being swallowed by opaque card fill
Add cheat-day allowance to macro summary
```

**Pull requests** should include:

- [ ] What changed and *why*
- [ ] `flutter analyze` clean
- [ ] `flutter test` passing
- [ ] Screenshots for any visual change — **in both light and dark mode**
- [ ] A note if you touched a reward loop, and why it stays un-gameable

Small, focused PRs get reviewed fast. A PR that renames things *and* adds a
feature *and* reformats a file will sit.

## Reporting bugs

A good report has:

1. What you expected, and what happened instead
2. Steps to reproduce
3. Device, OS and `flutter --version`
4. `flutter analyze` output if it's a build problem
5. A screenshot, if it's visual — and say which theme you were in

For anything security-related, **don't open a public issue** — see
[SECURITY.md](SECURITY.md).

---

<div align="center">

**Thanks for helping build FORGE.**

<sub>Maintained by <a href="https://github.com/techieRahul17">@techieRahul17</a></sub>

</div>
