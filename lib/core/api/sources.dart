import '../energy/period.dart';
import 'fox_ess/fox_ess_models.dart';
import 'solar_edge/site_energy_reading.dart';

/// Where production comes from.
abstract interface class SolarSource {
  Future<List<SiteEnergyReading>> energy(Period period);

  /// Current production in kW, or null if it was not reported.
  Future<double?> livePower();
}

/// Where grid and battery flows come from.
abstract interface class BatterySource {
  Future<FoxReport> report(Period period);
  Future<FoxLive> live();
}
