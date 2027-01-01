# Solar Monitor

An Android app that puts SolarEdge production and FoxESS battery data side by side, and
works out real consumption, self-consumption and savings.

**Status:** it reads a real plant, both on a phone and from the command line.

## Try the app

```sh
fvm flutter build apk --target-platform android-arm,android-arm64
```

It runs on Android 7.0 or later. Keep both platforms: without `android-arm` the APK still
installs on an older 32-bit phone, but the app closes as soon as it is opened.

Copy `build/app/outputs/flutter-apk/app-release.apk` to the phone and open it. On the first
start, enter the accounts or choose the sample data. Credentials are encrypted on the phone.

## Publish a release

Every release carries two APKs: 64 bit for nearly all phones, 32 bit for the older ones.

1. Raise `version` in `pubspec.yaml`, both the name and the number after `+`. Commit and push.
2. Write what changed, in Italian, in a Markdown file outside the repository.
3. Publish:

   ```sh
   tool/release.sh --publish /path/to/notes.md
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

## Credits

The SolarEdge login flow follows [solaredge-web](https://github.com/Solarlibs/solaredge-web)
(Apache-2.0).
