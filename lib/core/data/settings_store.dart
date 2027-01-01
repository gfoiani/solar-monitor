import 'dart:convert';

import '../energy/currency.dart';
import '../energy/prices.dart';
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
      if (settings.foxEss case final account?) 'foxEss': {'apiKey': account.apiKey, 'serial': account.serial},
      if (settings.prices case final list?)
        'prices': [
          for (final PriceEntry(:from, :prices) in list.entries)
            {'from': from.toIso8601String().substring(0, 10), 'buy': prices.buy, 'sell': prices.sell},
        ],
      'currency': settings.currency.code,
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
      {'apiKey': final String apiKey, 'serial': final String serial} => FoxEssAccount(apiKey: apiKey, serial: serial),
      _ => null,
    },
    prices: switch (json['prices']) {
      final List<dynamic> entries => PriceList.of(entries.map(_decodeEntry).nonNulls),
      // Up to version 0.1.0 there was a single price, without a date.
      {'buy': final num buy, 'sell': final num sell} => PriceList.single(
        EnergyPrices(buy: buy.toDouble(), sell: sell.toDouble()),
      ),
      _ => null,
    },
    // Up to version 0.1.2 every price was in euros.
    currency: switch (json['currency']) {
      final String code => Currency.ofCode(code) ?? Currency.eur,
      _ => Currency.eur,
    },
    isDemo: json['isDemo'] == true,
  );

  static PriceEntry? _decodeEntry(Object? json) => switch (json) {
    {'from': final String from, 'buy': final num buy, 'sell': final num sell} => switch (DateTime.tryParse(from)) {
      final month? => PriceEntry(
        from: month,
        prices: EnergyPrices(buy: buy.toDouble(), sell: sell.toDouble()),
      ),
      null => null,
    },
    _ => null,
  };
}
