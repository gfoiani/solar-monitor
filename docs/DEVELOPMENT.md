# Development

How to build, check and release Solar Monitor. What the app does and how to use it is in the
[README](../README.md), in Italian. The rules for changing the code are in [AGENTS.md](../AGENTS.md).

## Build

You need [FVM](https://fvm.app): the Flutter version is in `.fvmrc`.

```sh
fvm install
fvm flutter pub get
fvm flutter analyze
fvm flutter test
fvm flutter run
```

To look around without accounts, choose the sample data on the first screen.

```sh
fvm flutter build apk --target-platform android-arm,android-arm64
```

It runs on Android 7.0 or later. Keep both platforms: without `android-arm` the APK still
installs on an older 32-bit phone, but the app closes as soon as it is opened.

An APK signed with your own key cannot update one from the releases page: uninstall that first.

## Texts and languages

Texts are in `lib/l10n/app_<language>.arb`. `app_it.arb` is the template: it also declares the
values that each text takes. `fvm flutter pub get`, `test`, `run` and `build` write the Dart code
from them; after a change, `fvm flutter gen-l10n` does it alone.

To add a language:

1. Copy `app_en.arb` to `app_<code>.arb` and translate every text.
2. Add the language to `AppLanguage`, with its own name and the country to take formats from.
3. Run the tests: they check that no text or value is missing, and that every screen fits a
   small phone with very large text.

To add a currency, add it to `Currency` and its name to `currencyName` in every file.

## Branches

The project follows [git flow](https://nvie.com/posts/a-successful-git-branching-model/), with the
settings in `.gitflow`. They are for [git-flow-next](https://github.com/gittower/git-flow-next);
after cloning, copy them into your clone:

```sh
git switch develop
git flow config sync
```

| Branch | Starts from | Goes back to | For |
|---|---|---|---|
| `main` | | | Published versions only |
| `develop` | | | The next version |
| `feature/<name>`, `bugfix/<name>` | `develop` | `develop` | One change |
| `release/<version>` | `develop` | `main` and `develop` | Version number and last checks |
| `hotfix/<version>` | `main` | `main` and `develop` | An urgent fix of the published version |

```sh
git flow feature start night-rates
git flow feature finish night-rates
```

git flow makes no tags here: `tool/release.sh` does, once everything has been checked.

## Publish a release

Every release carries two APKs: 64 bit for nearly all phones, 32 bit for the older ones.

1. Start the branch with `git flow release start 0.3.0`, or `git flow hotfix start 0.2.1`.
2. Raise `version` in `pubspec.yaml`, both the name and the number after `+`, and commit.
3. Run `tool/release.sh`, which builds and checks without publishing.
4. On an emulator install the last published APK, save a price, then install the new one over it
   with `adb install -r`: the price must still be there.
5. Write what changed, in Italian, in a Markdown file outside the repository. Leave out which
   file to download: the script adds it.
6. Finish the branch, push and publish from `main`:

   ```sh
   git flow release finish 0.3.0
   git push origin main develop
   git switch main
   tool/release.sh --publish /path/to/notes.md
   git switch develop
   ```

The script runs the tests, builds both APKs, checks their signature, processor and version,
then creates the tag and the GitHub release. Without `--publish` it stops before that and
leaves the files in `build/release`.

## The signing key

Android installs an update only if it is signed with the same key as the app it replaces.
The release build reads the key from `android/key.properties`, which git ignores:

```properties
storeFile=/absolute/path/to/solar-monitor-release.jks
storePassword=...
keyAlias=solar-monitor
keyPassword=...
```

**Keep a private copy of both files away from this computer.** Without them the app can only
be uninstalled and installed again, and its accounts and prices entered again. Without
`key.properties` the APK comes out unsigned, and phones refuse it.

## Check the real data

1. Fill in `.env` (copy `.env.example` if it is missing). Git ignores it.
2. Run the probe for a past day:

   ```sh
   fvm dart run tool/probe.dart 2026-12-31
   ```

It works with only one of the two services configured, and never prints credentials.

| Variable | Where to find it |
|---|---|
| `SOLAREDGE_EMAIL`, `SOLAREDGE_PASSWORD` | The mySolarEdge login |
| `SOLAREDGE_SITE_ID` | The number in the monitoring.solaredge.com address after login |
| `FOXESS_API_KEY` | developer-eu.foxesscloud.com/apiKeys, **Generate API Key** |
| `FOXESS_DEVICE_SN` | Optional: needed only with more than one inverter |
