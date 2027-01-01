# Solar Monitor

An Android app that puts SolarEdge production and FoxESS battery data side by side, and
works out real consumption, self-consumption and savings.

**Status:** the data layer and the calculations are in place; the app screens are not.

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
