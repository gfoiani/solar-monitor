import '../../energy/production_history.dart';
import 'solar_plant.dart';

const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const _wattHoursPerKwh = 1000;

/// Joins every month of every year with the day the readings begin. Without that day, a
/// month before it would look like one that made nothing. Null if something is missing.
ProductionHistory? historyFrom(Map<String, dynamic> monthly, Map<String, dynamic> availability) {
  final since = readDay(availability['productionDataAvailableFrom']);
  final months = {
    for (final (index, name) in _months.indexed)
      if (monthly['${name}EnergyByYears'] case final List<dynamic> years)
        for (final item in years)
          if (item case {'year': final int year})
            DateTime(year, index + 1): switch (item['value']) {
              final num value => value / _wattHoursPerKwh,
              _ => null,
            },
  };
  return since == null || months.isEmpty ? null : ProductionHistory(since: since, months: Map.unmodifiable(months));
}
