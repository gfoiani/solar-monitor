import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_hour.dart';
import 'energy_slot.dart';

final class MergedDay {
  const MergedDay({required this.slots, required this.missingHours});

  final List<EnergySlot> slots;

  /// Hours left out because at least one service did not report a value.
  final List<int> missingHours;
}

/// The hours that [day] really has on the clock: the spring change skips one. This uses the
/// device's time zone, which is assumed to be the plant's.
List<int> hoursOf(DateTime day) => [
      for (var hour = 0; hour < hoursPerDay; hour++)
        if (DateTime(day.year, day.month, day.day, hour).hour == hour) hour,
    ];

/// Joins production from SolarEdge with grid and battery flows from FoxESS.
MergedDay mergeDay(DateTime day, List<SiteEnergyHour> solar, FoxDayReport fox) {
  final byHour = {
    for (final hour in hoursOf(day)) hour: _slot(day, hour, readingAt(day, hour, solar, (h) => h.production), fox),
  };
  return MergedDay(
    slots: List.unmodifiable(byHour.values.nonNulls),
    missingHours: List.unmodifiable([
      for (final MapEntry(key: hour, value: slot) in byHour.entries)
        if (slot == null) hour,
    ]),
  );
}

/// One SolarEdge value for one hour of [day], or null if it was not reported.
///
/// An hour has two readings when the clocks go back; both must be known.
double? readingAt(
  DateTime day,
  int hour,
  List<SiteEnergyHour> solar,
  double? Function(SiteEnergyHour) value,
) {
  final readings = solar
      .where((h) =>
          h.start.year == day.year &&
          h.start.month == day.month &&
          h.start.day == day.day &&
          h.start.hour == hour)
      .map(value)
      .toList();
  return readings.isEmpty || readings.contains(null) ? null : readings.nonNulls.reduce((a, b) => a + b);
}

EnergySlot? _slot(DateTime day, int hour, double? production, FoxDayReport fox) =>
    switch ((
      production,
      fox.gridImport[hour],
      fox.gridExport[hour],
      fox.batteryCharge[hour],
      fox.batteryDischarge[hour],
    )) {
      (
        final production?,
        final gridImport?,
        final gridExport?,
        final batteryCharge?,
        final batteryDischarge?,
      ) =>
        EnergySlot(
          start: DateTime(day.year, day.month, day.day, hour),
          production: production,
          gridImport: gridImport,
          gridExport: gridExport,
          batteryCharge: batteryCharge,
          batteryDischarge: batteryDischarge,
        ),
      _ => null,
    };
