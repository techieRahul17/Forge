<div align="center">

<img src="docs/banner.svg" alt="FORGE" width="100%">

# Security Policy

</div>

---

## Supported versions

FORGE ships from `main`. Security fixes land there and go out in the next
release; older tags are not patched.

| Version | Supported |
|---|:--:|
| `main` (latest release) | ✅ |
| Older tags | ❌ |

## Reporting a vulnerability

**Please do not open a public issue for a security problem.** A public report
tells everyone about the hole before there's a fix.

Instead, use GitHub's private vulnerability reporting:

> **[→ Report a vulnerability privately](https://github.com/techieRahul17/forge/security/advisories/new)**
>
> Or: the repository's **Security** tab → **Report a vulnerability**.

This opens a private advisory only you and the maintainer can see, and it keeps
the whole conversation — plus the eventual fix and CVE, if one is warranted — in
one place.

### What to include

The more of this you can provide, the faster it gets fixed:

- The type of issue and which component it affects
- Steps to reproduce, or a proof of concept
- The version, commit or tag you tested
- Your assessment of the impact — what can an attacker actually do?
- Any suggested mitigation

### What to expect

| Stage | Target |
|---|---|
| Acknowledgement | Within **3 days** |
| Initial assessment | Within **7 days** |
| Fix or mitigation plan | Within **30 days** for confirmed issues |

You'll be credited in the advisory and release notes unless you'd rather stay
anonymous — just say so.

## Scope

FORGE is a **local-first** app. It stores everything on-device in Hive and, apart
from optional AI coach calls, doesn't talk to a server. That shapes what's
in scope.

**In scope:**

- Leakage of the `ANTHROPIC_API_KEY` or any other secret from `.env`
- Data exposed through Android/iOS backup, logs, or inter-app surfaces
- Injection through user-controlled text reaching the AI prompt layer
- Local data being readable by other apps on the device
- Dependency vulnerabilities with a realistic path to exploitation here
- Anything that lets stored training data be tampered with from outside the app

**Out of scope:**

- Attacks needing physical access to an unlocked, rooted or jailbroken device
- A user editing their *own* local data on their own device — it's their data,
  and there is no server trusting it
- Social engineering of users or the maintainer
- Vulnerabilities in Flutter, Dart or the OS itself (report those upstream)
- Missing hardening that has no demonstrated impact

## Handling your API key

The AI coach reads `ANTHROPIC_API_KEY` from `.env`, which is **gitignored and
must stay that way**.

Two things worth being clear about:

- **Never commit a real key.** If you do, revoke it immediately — rotating is
  the only real fix; deleting the commit is not, because it's already in every
  clone and in GitHub's cache.
- **A key bundled in a shipped app is not secret.** `.env` is compiled in as an
  asset, and anyone can unpack an APK. Fine for a personal build; if you ever
  distribute FORGE publicly with AI enabled, put the key behind a backend you
  control and have the app call that instead.

The app is built to run without a key at all — `AiClient` falls back to an
offline engine — so no user is ever forced to ship one.

---

<div align="center">

<sub>Thank you for reporting responsibly.</sub>

<sub>Maintained by <a href="https://github.com/techieRahul17">@techieRahul17</a></sub>

</div>
