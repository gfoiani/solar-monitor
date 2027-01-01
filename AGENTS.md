# AGENTS.md

Rules for anyone, human or AI agent, changing Solar Monitor: an Android app (Flutter)
that joins SolarEdge production with FoxESS battery and grid data, so that one family can
see real consumption, self-consumption and savings in one place. There is no server: the
phone talks to the two clouds directly.

## ECC skills

If the ECC skills (`ecc:*`) are available in the session, use them. Load the matching one
**before** starting the work, not after:

| Work | Skill |
|---|---|
| Planning a feature | `ecc:plan` |
| New feature, bug fix, refactor | `ecc:tdd-workflow` |
| Dart or Flutter code | `ecc:dart-flutter-patterns` |
| Login, credentials, storage, network calls | `ecc:security-review` |
| Reviewing Dart or Flutter changes | `ecc:flutter-dart-code-review` |
| Checking before calling work done | `ecc:verification-loop` |

If they are not installed, carry on without them: the rules below still apply.

## Commands

Everything goes through `fvm` (Flutter 3.50.4, see `.fvmrc`).

```sh
fvm flutter analyze
fvm flutter test --coverage              # keep line coverage at 80% or more
fvm dart run tool/probe.dart 2026-12-31  # reads the real plant, needs .env
```

## Architecture

| Path | Owns | Must not |
|---|---|---|
| `lib/core/api` | HTTP clients for SolarEdge and FoxESS | Compute energy or savings |
| `lib/core/energy` | Merging, energy balance, savings: pure functions | Do I/O |
| `lib/core/diagnostics` | What the probe says about the plant | Do I/O |
| `tool/` | Command-line entry points | Hold logic that `lib/` could test |

`lib/core` must not import Flutter, because `tool/probe.dart` runs on plain Dart.

## Rules that matter here

- **Missing is not zero.** A value a service did not report stays `null`. Showing 0 kWh
  for a failed read is the very problem this app exists to solve.
- **Production comes from SolarEdge; battery and grid come from FoxESS.** FoxESS reports
  0 production on this plant.
- **Read only.** The FoxESS key can also change inverter settings. Never add a call to a
  `set` or `enable` endpoint.
- **Credentials** go only to their own service, over HTTPS. Never log them, put them in
  an error message, or commit them. `.env` is for the probe and is ignored by git.
- **The SolarEdge login is not an official API.** It mirrors what the website does, after
  [solaredge-web](https://github.com/Solarlibs/solaredge-web) (Apache-2.0). Expect it to
  break, and fail with a clear message when it does.
- **FoxESS limits**: 1,440 calls a day per inverter, one a second per endpoint. Its
  signature joins the parts with the literal characters `\r\n`, not a line break.
- Immutable models, small files, tests first. Tests never touch the network.
- Text shown to the user is in Italian; code, comments and docs are in English.
- Commit only when asked. Conventional Commits, no attribution trailer.
