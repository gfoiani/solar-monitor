# Solar Monitor

An Android app that puts SolarEdge production and FoxESS battery data side by side, and
works out real consumption, self-consumption and savings.

**Status:** it reads a real plant, checked from the command line with the same code as the
app. The screens have been tried with sample data only.

## Try the app

```sh
fvm flutter build apk --target-platform android-arm64
```

Copy `build/app/outputs/flutter-apk/app-release.apk` to the phone and open it. On the first
start, enter the accounts or choose the sample data. Credentials are encrypted on the phone.

The APK is signed with the debug key of the computer that builds it: an update must be built
on the same computer, or the app has to be uninstalled first.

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
