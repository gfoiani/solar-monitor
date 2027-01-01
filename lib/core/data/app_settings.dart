import '../api/api_exception.dart';
import '../energy/currency.dart';
import '../energy/prices.dart';

final class SolarEdgeAccount {
  const SolarEdgeAccount({required this.email, required this.password, required this.siteId});

  final String email;
  final String password;
  final String siteId;
}

final class FoxEssAccount {
  const FoxEssAccount({required this.apiKey, required this.serial});

  final String apiKey;
  final String serial;
}

/// What the user set up. Either account can be missing.
final class AppSettings {
  const AppSettings({this.solarEdge, this.foxEss, this.prices, this.currency = Currency.eur, this.isDemo = false});

  final SolarEdgeAccount? solarEdge;
  final FoxEssAccount? foxEss;
  final PriceList? prices;

  /// What [prices] are in.
  final Currency currency;

  /// Shows sample data instead of a real plant.
  final bool isDemo;

  AppSettings withPrices(PriceList? prices) =>
      AppSettings(solarEdge: solarEdge, foxEss: foxEss, prices: prices, currency: currency, isDemo: isDemo);

  /// The prices stay as they are: nothing is converted.
  AppSettings withCurrency(Currency currency) =>
      AppSettings(solarEdge: solarEdge, foxEss: foxEss, prices: prices, currency: currency, isDemo: isDemo);

  /// A real plant takes the place of the sample one.
  AppSettings withAccounts({required SolarEdgeAccount? solarEdge, required FoxEssAccount? foxEss}) =>
      AppSettings(solarEdge: solarEdge, foxEss: foxEss, prices: prices, currency: currency);

  AppSettings without(ApiService service) => AppSettings(
    solarEdge: service == ApiService.solarEdge ? null : solarEdge,
    foxEss: service == ApiService.foxEss ? null : foxEss,
    prices: prices,
    currency: currency,
    isDemo: isDemo,
  );
}
