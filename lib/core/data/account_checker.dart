import 'package:http/http.dart' as http;

import '../api/fox_ess/fox_ess_client.dart';
import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/solar_edge_client.dart';
import '../energy/period.dart';
import 'app_settings.dart';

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
