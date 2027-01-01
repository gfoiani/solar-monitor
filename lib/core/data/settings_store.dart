import 'dart:convert';

import '../energy/savings.dart';
import 'app_settings.dart';
import 'key_value_store.dart';

/// Keeps [AppSettings], credentials included: the store behind it must be encrypted.
final class SettingsStore {
  const SettingsStore(this._store);

  static const storageKey = 'settings.v1';

  final KeyValueStore _store;

  /// Null before the first setup, and when the saved data cannot be read.
  Future<AppSettings?> load() async {
    final raw = await _store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic> ? _decode(json) : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(AppSettings settings) => _store.write(
        storageKey,
        jsonEncode({
          if (settings.solarEdge case final account?)
            'solarEdge': {'email': account.email, 'password': account.password, 'siteId': account.siteId},
          if (settings.foxEss case final account?)
            'foxEss': {'apiKey': account.apiKey, 'serial': account.serial},
          if (settings.prices case final prices?) 'prices': {'buy': prices.buy, 'sell': prices.sell},
          'isDemo': settings.isDemo,
        }),
      );

  Future<void> clear() => _store.clear();

  static AppSettings _decode(Map<String, dynamic> json) => AppSettings(
        solarEdge: switch (json['solarEdge']) {
          {'email': final String email, 'password': final String password, 'siteId': final String siteId} =>
            SolarEdgeAccount(email: email, password: password, siteId: siteId),
          _ => null,
        },
        foxEss: switch (json['foxEss']) {
          {'apiKey': final String apiKey, 'serial': final String serial} =>
            FoxEssAccount(apiKey: apiKey, serial: serial),
          _ => null,
        },
        prices: switch (json['prices']) {
          {'buy': final num buy, 'sell': final num sell} =>
            EnergyPrices(buy: buy.toDouble(), sell: sell.toDouble()),
          _ => null,
        },
        isDemo: json['isDemo'] == true,
      );
}
