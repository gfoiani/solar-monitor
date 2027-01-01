import 'package:http/http.dart' as http;

import '../../core/api/fox_ess/fox_ess_client.dart';
import '../../core/api/fox_ess/fox_ess_models.dart';
import '../../core/api/solar_edge/solar_edge_client.dart';
import '../../core/data/app_settings.dart';
import '../../core/energy/period.dart';

/// Tries the accounts before they are saved. Throws an `ApiException` when one fails.
final class AccountChecker {
  const AccountChecker({required this._client, required this._now});

  final http.Client _client;
  final DateTime Function() _now;

  Future<void> checkSolarEdge(SolarEdgeAccount account) => SolarEdgeClient(
        email: account.email,
        password: account.password,
        siteId: account.siteId,
        client: _client,
        now: _now,
      ).energy(Period.day(_now()));

  Future<List<FoxDevice>> foxDevices(String apiKey) =>
      FoxEssClient(apiKey: apiKey, client: _client, now: _now).devices();
}
