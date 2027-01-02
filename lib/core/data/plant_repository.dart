import '../api/api_exception.dart';
import '../api/fox_ess/battery_plant.dart';
import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../api/solar_edge/solar_plant.dart';
import '../energy/panel_comparison.dart';
import '../energy/period.dart';
import '../energy/period_energy.dart';
import '../energy/production_history.dart';

export '../energy/period_energy.dart' show DayTotal;

/// What one service gave. With an [error], [value] is the last saved one, if any. With
/// neither, the service is not set up.
final class SourceReading<T extends Object> {
  const SourceReading({this.value, this.savedAt, this.error});

  final T? value;

  /// When the value was true, as far as it is known.
  final DateTime? savedAt;
  final ApiException? error;

  SourceReading<T> withValue(T value) => SourceReading(value: value, savedAt: savedAt, error: error);
}

final class PeriodReading {
  const PeriodReading({required this.solar, required this.fox, this.total});

  final SourceReading<List<SiteEnergyReading>> solar;
  final SourceReading<FoxReport> fox;

  /// Only for a day, when its month could be read too.
  final DayTotal? total;
}

final class LiveReading {
  const LiveReading({required this.solar, required this.fox});

  /// Production in kW.
  final SourceReading<double> solar;
  final SourceReading<FoxLive> fox;
}

/// What the plant is made of and how it is doing.
final class PlantDetails {
  const PlantDetails({required this.solar, required this.battery});

  final SourceReading<SolarPlant> solar;
  final SourceReading<BatteryPlant> battery;
}

abstract interface class PlantRepository {
  Future<PeriodReading> period(Period period);
  Future<LiveReading> live();

  /// Nominal capacity of the battery in kWh.
  Future<SourceReading<double>> batteryCapacity();

  Future<PlantDetails> details();

  /// The energy of each panel. Empty when they are not measured one by one.
  Future<SourceReading<List<PanelEnergy>>> panels(Period period);

  /// Every month since the first reading.
  Future<SourceReading<ProductionHistory>> productionHistory();
}
