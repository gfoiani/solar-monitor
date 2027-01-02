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
fvm flutter pub get                      # also writes the Dart code of the translations
fvm flutter gen-l10n                     # the same, after changing an .arb file
fvm dart format lib test tool            # 120 columns, set in analysis_options.yaml
fvm flutter analyze
fvm flutter test --coverage              # keep line coverage at 80% or more
fvm dart run tool/probe.dart 2026-12-31  # reads the real plant, needs .env
fvm flutter build apk --target-platform android-arm,android-arm64  # 32-bit phones too
```

## Architecture

| Path | Owns | Must not |
|---|---|---|
| `lib/core/api` | HTTP clients for SolarEdge and FoxESS | Compute energy or savings |
| `lib/core/energy` | Merging, energy balance, savings: pure functions | Do I/O |
| `lib/core/data` | Settings, saved readings, account check, sample plant | Know about screens |
| `lib/core/diagnostics` | What the probe says about the plant | Do I/O |
| `lib/storage` | Encrypted store (credentials) and plain store (readings) | Mix the two |
| `lib/providers.dart`, `lib/account_actions.dart` | Riverpod wiring; changes that span settings, sessions and cache | Hold UI |
| `lib/features` | One folder per screen | Call the clouds directly |
| `lib/l10n` | Every text shown to the user, one `.arb` file per language | Hold other Dart code: git ignores it, it is generated |
| `lib/shared` | Formatting, charts and cards used by several screens | Depend on a feature |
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
- **Never repeat a login by itself.** Automatic retries are off in Riverpod, and the
  SolarEdge client pauses after an unexpected answer, or one lost after the password was
  sent: repeated attempts can lock the account. A refused password is remembered across
  restarts, until the accounts are saved again.
- **Copies of a different age are not joined as they are.** When one service fails, its saved
  copy may hold half a day. `withEvenCopies` drops the steps that were not over by then.
- **A whole period is still checked for corrections**, once a day for 30 days after its end.
  A failed or partial answer never replaces the whole copy.
- **Energy is attributed panels first.** What was stored or sold came from the panels as far as
  they produced it, the rest from the grid or the battery. So the shares on screen add up, and
  bought energy that went through the battery counts as bought.
- **The battery inverter is not a saving.** It draws about 50 W, losses included, and that is in
  the consumption worked out from the flows. The actual cost already holds it, the cost without the
  plant must not: `inverterUse` takes it out of the savings, on the battery's side.
- **A green mark needs an answer.** Say that all is well only when the service said so: an unknown
  number of faults, or a panel without data, is not "no problems". A saved copy never shows a state.
- **Plant details never show serial numbers or the address**, and the models do not hold them.
- **Prices have a history.** Each holds from the first day of a month until the next one, the
  first also covers everything before, the last has no end. Savings are worked out month by
  month or day by day, never on the total of a period with today's price.
- **Release APKs are signed with the key in `android/key.properties`**, never with the debug
  key: an app signed with another key cannot be updated. See docs/DEVELOPMENT.md.
- **An update never loses accounts and prices.** Install over the old version with
  `adb install -r`, and never uninstall the app from someone's phone without saying first that
  this erases them. What is saved keeps its key and names, or gets a migration with a test.
- **A GitHub release always has both APKs, 32 and 64 bit.** Make it only with
  `tool/release.sh --publish`, never by hand, and only when asked.
- **Sample data are always labelled** on screen, and never mixed with real ones.
- UI imports `package:material_ui/material_ui.dart`, not `flutter/material.dart`.
- **The SolarEdge login is not an official API.** It mirrors what the website does, after
  [solaredge-web](https://github.com/Solarlibs/solaredge-web) (Apache-2.0). Expect it to
  break, and fail with a clear message when it does.
- **FoxESS limits**: 1,440 calls a day per inverter, one a second per endpoint. Its
  signature joins the parts with the literal characters `\r\n`, not a line break.
- **FoxESS has no weekly report**: a week is cut out of the months it touches.
- Immutable models, small files, tests first. Tests never touch the network.
- **No text in the code.** What the user reads is in `lib/l10n/app_*.arb`, in all six languages;
  Italian is the template. `lib/core` raises a kind of failure (`ApiFailure`) and
  `lib/shared/failure_texts.dart` turns it into words. Tests check both.
- **Numbers, money and dates go through `Formats`**, which knows the language and the country.
- **A currency is only a name for the prices.** It is saved with them, a missing one is the euro,
  and changing it converts nothing. The language and the theme are saved apart, and outlive
  "delete all data".
- The README and the release notes are in Italian; code, comments and the other docs in English.
- **The repository is public.** No credentials, serial numbers, Site IDs or personal details in
  code, tests, docs, screenshots or commit messages. Screenshots use the sample data.
- After a UI change, look at it on an emulator: tests do not notice an invisible bar.
- **Branches follow git flow**, set up in `.gitflow`. `main` holds only what was released, work
  goes on `develop` or on a `feature/` or `bugfix/` branch started from it, and an urgent fix of a
  published version on `hotfix/`. Never commit to `main` directly. See docs/DEVELOPMENT.md.
- Commit only when asked. Conventional Commits, no attribution trailer.

## What the real plant showed

Checked on real accounts on 1 January 2027, for day, week, month, year and live values:

- SolarEdge says "wrong password" with HTTP 400 and the login form again.
- SolarEdge sends `null` at night, when the inverter sleeps. `isDarkHour` turns that into a
  known zero; by day `null` stays unknown.
- FoxESS hours are rounded down to 0.1 kWh, are zero while its logger is offline, and are
  missing for days some months old. Its daily totals are right: a day takes its totals from
  the month report, and uses the hours only for the chart.
- The second FoxESS sensor (CT2) does follow the panels, but FoxESS leaves it out of its own
  production and consumption. That is why its app shows 0 production.
- SolarEdge leaves the panels out of the layout unless asked with `include-optimizers=true`.
- Its monthly history reads 0, not `null`, before `productionDataAvailableFrom`.
- FoxESS sends 0 for what it does not measure, such as the battery health, and some numbers as text.
- Over a year the panels stay within a tenth of the middle one, in December within a fifth, because of
  shade: `weakPanelFrom` is a quarter.

Still to check:

- SolarEdge in the current hour, by day: if it averages only the minutes so far, the last
  bar of today's chart is overstated until the hour ends.
- Live power by day.
