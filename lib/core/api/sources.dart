import '../energy/panel_comparison.dart';
import '../energy/period.dart';
import '../energy/production_history.dart';
import 'fox_ess/battery_plant.dart';
import 'fox_ess/fox_ess_models.dart';
import 'solar_edge/site_energy_reading.dart';
import 'solar_edge/solar_plant.dart';

/// Where production comes from.
abstract interface class SolarSource {
  Future<List<SiteEnergyReading>> energy(Period period);

  /// Current production in kW, or null if it was not reported.
  Future<double?> livePower();

  Future<SolarPlant> plant();

  /// The energy of each panel. Empty when they are not measured one by one.
  Future<List<PanelEnergy>> panels(Period period);

  /// Every month since the first reading.
  Future<ProductionHistory> productionHistory();
}

/// Where grid and battery flows come from.
abstract interface class BatterySource {
  /// A day, a month or a year: there is no weekly report.
  Future<FoxReport> report(Period period);
  Future<FoxLive> live();

  /// Nominal capacity in kWh, or null if it was not reported.
  Future<double?> capacityKwh();

  Future<BatteryPlant> plant();
}
