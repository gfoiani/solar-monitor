import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import 'energy_slot.dart';
import 'energy_summary.dart';
import 'period.dart';

final class EnergyBucket {
  const EnergyBucket({required this.start, required this.production, required this.slot});

  final DateTime start;

  /// From SolarEdge, known even when FoxESS is not.
  final double? production;

  /// Every flow together. Null when at least one of them is unknown.
  final EnergySlot? slot;
}

/// SolarEdge production joined with FoxESS grid and battery flows over one period.
final class PeriodEnergy {
  const PeriodEnergy._({
    required this.period,
    required this.buckets,
    required this.gaps,
    required this.knownUntil,
    required this.production,
    required this.summary,
  });

  /// A null source is one that was not read at all: it makes no gaps.
  factory PeriodEnergy.merge(
    Period period, {
    required List<SiteEnergyReading>? solar,
    required FoxReport? fox,
    required DateTime now,
  }) {
    final buckets = [
      for (final start in period.buckets)
        if (start.isBefore(now)) _bucket(period, start, solar, fox),
    ];
    bool isKnown(EnergyBucket bucket) =>
        (solar == null || bucket.production != null) &&
        (fox == null || fox.isKnownAt(period.indexOf(bucket.start)));

    // While the period is going on, the services lag behind: the tail is late, not missing.
    final lastKnown = buckets.lastIndexWhere(isKnown);
    final arrived = period.isOngoing(now) ? buckets.take(lastKnown + 1) : buckets;
    final slots = buckets.map((b) => b.slot).nonNulls;
    final productions = buckets.map((b) => b.production).nonNulls;

    return PeriodEnergy._(
      period: period,
      buckets: List.unmodifiable(buckets),
      gaps: List.unmodifiable(arrived.where((b) => !isKnown(b)).map((b) => b.start)),
      knownUntil: lastKnown < 0 ? null : _endOf(period, buckets[lastKnown].start),
      production: productions.isEmpty ? null : productions.reduce((a, b) => a + b),
      summary: slots.isEmpty ? null : EnergySummary.of(slots),
    );
  }

  final Period period;

  /// Only the buckets that have started.
  final List<EnergyBucket> buckets;

  /// Buckets left out of the totals because a service did not report them.
  final List<DateTime> gaps;

  /// The end of the last bucket that is known. Later ones have not arrived yet.
  final DateTime? knownUntil;

  final double? production;
  final EnergySummary? summary;

  static EnergyBucket _bucket(Period period, DateTime start, List<SiteEnergyReading>? solar, FoxReport? fox) {
    final production = solar == null ? null : sumAt(period, start, solar, (r) => r.production);
    return EnergyBucket(
      start: start,
      production: production,
      slot: fox == null ? null : _slot(production, fox, period.indexOf(start)),
    );
  }

  static EnergySlot? _slot(double? production, FoxReport fox, int index) => switch ((
        production,
        fox.gridImport[index],
        fox.gridExport[index],
        fox.batteryCharge[index],
        fox.batteryDischarge[index],
      )) {
        (
          final production?,
          final gridImport?,
          final gridExport?,
          final batteryCharge?,
          final batteryDischarge?,
        ) =>
          EnergySlot(
            production: production,
            gridImport: gridImport,
            gridExport: gridExport,
            batteryCharge: batteryCharge,
            batteryDischarge: batteryDischarge,
          ),
        _ => null,
      };

  static DateTime _endOf(Period period, DateTime bucket) => switch (period.kind) {
        PeriodKind.day => bucket.add(const Duration(hours: 1)),
        PeriodKind.week || PeriodKind.month => DateTime(bucket.year, bucket.month, bucket.day + 1),
        PeriodKind.year => DateTime(bucket.year, bucket.month + 1),
      };
}

/// One SolarEdge value for one bucket, or null if it was not reported. An hour has two
/// readings when the clocks go back; both must be known.
double? sumAt(
  Period period,
  DateTime bucket,
  List<SiteEnergyReading> solar,
  double? Function(SiteEnergyReading) value,
) {
  final readings = solar.where((r) => period.bucketOf(r.start) == bucket).map(value).toList();
  return readings.isEmpty || readings.contains(null) ? null : readings.nonNulls.reduce((a, b) => a + b);
}
