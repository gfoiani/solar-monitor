import '../api/api_exception.dart';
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
  const AppSettings({this.solarEdge, this.foxEss, this.prices, this.isDemo = false});

  final SolarEdgeAccount? solarEdge;
  final FoxEssAccount? foxEss;
  final PriceList? prices;

  /// Shows sample data instead of a real plant.
  final bool isDemo;

  AppSettings withPrices(PriceList? prices) =>
      AppSettings(solarEdge: solarEdge, foxEss: foxEss, prices: prices, isDemo: isDemo);

  AppSettings without(ApiService service) => AppSettings(
    solarEdge: service == ApiService.solarEdge ? null : solarEdge,
    foxEss: service == ApiService.foxEss ? null : foxEss,
    prices: prices,
    isDemo: isDemo,
  );
}
