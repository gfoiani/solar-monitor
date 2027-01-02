import 'dart:math';

import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../energy/energy_slot.dart';
import '../energy/energy_summary.dart';
import '../energy/inverter_use.dart';
import '../energy/period.dart';
import 'plant_repository.dart';

const _peakKw = 5.0;
const _batteryKwh = 10.0;
const _batteryKw = 3.0;
const _minLevel = 0.1;

// In hours.
const _solarNoon = 13;
const _averageHalfDaylight = 6.0;

// Typical use of a house, by hour, in kWh.
const _homeUse = [
  0.25, 0.2, 0.2, 0.2, 0.2, 0.25, 0.4, 0.7, 0.6, 0.4, 0.4, 0.5, //
  0.8, 0.7, 0.4, 0.4, 0.4, 0.5, 0.8, 1.2, 1.1, 0.8, 0.5, 0.3,
];

/// An invented plant, to look around the app without credentials. The interface must always
/// say that these are sample data.
final class DemoPlantRepository implements PlantRepository {
  const DemoPlantRepository({required this._now});

  final DateTime Function() _now;

  @override
  Future<PeriodReading> period(Period period) async {
    final now = _now();
    final totals = {
      for (final bucket in period.buckets)
        if (bucket.isBefore(now)) bucket: EnergySummary.of(_slotsOf(period, bucket, now).map((h) => h.slot)),
    };
    List<double?> series(double Function(EnergySummary) flow) {
      final byIndex = {for (final MapEntry(:key, :value) in totals.entries) period.indexOf(key): flow(value)};
      return List.unmodifiable([for (var i = 0; i < period.length; i++) byIndex[i]]);
    }

    return PeriodReading(
      solar: SourceReading(
        savedAt: now,
        value: [
          for (final MapEntry(:key, :value) in totals.entries)
            SiteEnergyReading(start: key, production: value.production),
        ],
      ),
      fox: SourceReading(
        savedAt: now,
        value: FoxReport(
          gridImport: series((t) => t.gridImport),
          gridExport: series((t) => t.gridExport),
          batteryCharge: series((t) => t.batteryCharge),
          batteryDischarge: series((t) => t.batteryDischarge),
          load: series((t) => t.consumption),
          production: series((_) => 0),
        ),
      ),
    );
  }

  @override
  Future<LiveReading> live() async {
    final now = _now();
    final (:slot, :level) = _day(now)[now.hour];
    return LiveReading(
      solar: SourceReading(value: slot.production, savedAt: now),
      fox: SourceReading(
        savedAt: now,
        value: FoxLive(
          gridImport: slot.gridImport,
          gridExport: slot.gridExport,
          batteryCharge: slot.batteryCharge,
          batteryDischarge: slot.batteryDischarge,
          batteryLevel: level * 100,
        ),
      ),
    );
  }

  @override
  Future<SourceReading<double>> batteryCapacity() async => SourceReading(value: _batteryKwh, savedAt: _now());

  static Iterable<_DemoHour> _slotsOf(Period period, DateTime bucket, DateTime now) {
    final days = switch (period.kind) {
      PeriodKind.day || PeriodKind.week || PeriodKind.month => [bucket],
      PeriodKind.year => Period.month(bucket).buckets,
    };
    return days.expand((day) {
      final hours = _day(day);
      return [
        for (final (hour, value) in hours.indexed)
          if ((period.kind != PeriodKind.day || hour == bucket.hour) &&
              DateTime(day.year, day.month, day.day, hour).isBefore(now))
            value,
      ];
    });
  }

  /// A day starts with the charge left by the one before.
  static List<_DemoHour> _day(DateTime date) {
    final dayBefore = _simulate(DateTime(date.year, date.month, date.day - 1), _minLevel);
    return _simulate(date, dayBefore.last.level);
  }

  /// The sun feeds the house first, then the battery, then the grid.
  static List<_DemoHour> _simulate(DateTime date, double startLevel) {
    final dayOfYear = date.difference(DateTime(date.year)).inDays;
    final summer = -cos(2 * pi * (dayOfYear + 10) / 365);
    final season = 0.6 + 0.4 * summer;
    final halfDaylight = _averageHalfDaylight + 1.5 * summer;
    final weather = 0.35 + 0.65 * Random(date.year * 1000 + dayOfYear).nextDouble();

    return [for (var hour = 0; hour < 24; hour++) hour].fold(const <_DemoHour>[], (hours, hour) {
      final stored = (hours.lastOrNull?.level ?? startLevel) * _batteryKwh;
      final fromNoon = (hour - _solarNoon).abs() / halfDaylight;
      final production = fromNoon < 1 ? _peakKw * season * weather * cos(pi / 2 * fromNoon) : 0.0;
      final balance = production - _homeUse[hour] - inverterKw;
      final charge = min(max(0.0, balance), min(_batteryKw, _batteryKwh - stored));
      final discharge = min(max(0.0, -balance), min(_batteryKw, max(0.0, stored - _minLevel * _batteryKwh)));
      final slot = EnergySlot(
        production: production,
        gridImport: max(0, -balance) - discharge,
        gridExport: max(0, balance) - charge,
        batteryCharge: charge,
        batteryDischarge: discharge,
      );
      return [...hours, (slot: slot, level: (stored + charge - discharge) / _batteryKwh)];
    });
  }
}

typedef _DemoHour = ({EnergySlot slot, double level});
