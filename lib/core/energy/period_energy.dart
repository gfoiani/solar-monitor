import 'dart:math';

import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import 'energy_slot.dart';
import 'energy_summary.dart';
import 'period.dart';

final class EnergyBucket {
  const EnergyBucket({required this.start, required this.elapsed, required this.production, required this.slot});

  final DateTime start;

  /// How much of it had passed when it was read: all of it, except for the one going on.
  final Duration elapsed;

  /// From SolarEdge, known even when FoxESS is not.
  final double? production;

  /// Every flow together. Null when at least one of them is unknown.
  final EnergySlot? slot;
}

/// What the services say about a whole day. They also report it hour by hour, but FoxESS
/// rounds each hour down and leaves at zero those it was offline.
final class DayTotal {
  const DayTotal({required this.production, required this.slot});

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
    required this.hasCompleteTotals,
    required this.missingFromBuckets,
    required this.isSumOfHours,
  });

  /// A null source is one that was not read at all: it makes no gaps. What [total] knows
  /// takes the place of the sum of the buckets. A saved copy was read at [readAt], before [now].
  factory PeriodEnergy.merge(
    Period period, {
    required List<SiteEnergyReading>? solar,
    required FoxReport? fox,
    required DateTime now,
    DayTotal? total,
    DateTime? readAt,
  }) {
    final until = readAt != null && readAt.isBefore(now) ? readAt : now;
    final buckets = [
      for (final start in period.buckets)
        if (start.isBefore(now)) _bucket(period, start, solar, fox, until),
    ];
    bool isKnown(EnergyBucket bucket) =>
        (solar == null || bucket.production != null) && (fox == null || fox.isKnownAt(period.indexOf(bucket.start)));

    // While the period is going on, the services lag behind: the tail is late, not missing.
    final lastKnown = buckets.lastIndexWhere(isKnown);
    final arrived = period.isOngoing(now) ? buckets.take(lastKnown + 1) : buckets;
    final slots = buckets.map((b) => b.slot).nonNulls;
    final productions = buckets.map((b) => b.production).nonNulls;

    final gaps = arrived.where((b) => !isKnown(b)).map((b) => b.start);
    final sum = slots.isEmpty ? null : EnergySummary.of(slots);
    final whole = switch (total?.slot) {
      final slot? => EnergySummary.of([slot]),
      null => null,
    };

    return PeriodEnergy._(
      period: period,
      buckets: List.unmodifiable(buckets),
      gaps: List.unmodifiable(gaps),
      knownUntil: lastKnown < 0 ? null : period.endOf(buckets[lastKnown].start),
      production: total?.production ?? (productions.isEmpty ? null : productions.reduce((a, b) => a + b)),
      summary: whole ?? sum,
      hasCompleteTotals: gaps.isEmpty || whole != null || (fox == null && total?.production != null),
      missingFromBuckets: whole == null ? 0 : _largestShortfall(whole, sum ?? EnergySummary.of(const [])),
      isSumOfHours: total != null && whole == null && sum != null,
    );
  }

  final Period period;

  /// Only the buckets that have started.
  final List<EnergyBucket> buckets;

  /// Buckets that a service did not report. See [hasCompleteTotals].
  final List<DateTime> gaps;

  /// The end of the last bucket that is known. Later ones have not arrived yet.
  final DateTime? knownUntil;

  final double? production;
  final EnergySummary? summary;

  /// False when the totals leave out the [gaps].
  final bool hasCompleteTotals;

  /// How much energy, in kWh, the buckets leave out of the flow where they miss the most.
  final double missingFromBuckets;

  /// Whether the day's own totals could not be read: the hours of FoxESS add up to less.
  final bool isSumOfHours;

  /// One flow at a time: in consumption, a missing purchase and a missing sale cancel out.
  static double _largestShortfall(EnergySummary whole, EnergySummary sum) => [
    whole.gridImport - sum.gridImport,
    whole.gridExport - sum.gridExport,
    whole.batteryCharge - sum.batteryCharge,
    whole.batteryDischarge - sum.batteryDischarge,
  ].fold(0, max);

  static EnergyBucket _bucket(
    Period period,
    DateTime start,
    List<SiteEnergyReading>? solar,
    FoxReport? fox,
    DateTime until,
  ) {
    final end = period.endOf(start);
    final elapsed = (until.isBefore(end) ? until : end).difference(start);
    final production = solar == null ? null : sumAt(period, start, solar, (r) => r.production);
    return EnergyBucket(
      start: start,
      elapsed: elapsed.isNegative ? Duration.zero : elapsed,
      production: production,
      slot: fox == null ? null : slotAt(production, fox, period.indexOf(start)),
    );
  }

  /// Joins one production with the FoxESS flows at [index]. Null when any is unknown.
  static EnergySlot? slotAt(double? production, FoxReport fox, int index) => switch ((
    production,
    fox.gridImport[index],
    fox.gridExport[index],
    fox.batteryCharge[index],
    fox.batteryDischarge[index],
  )) {
    (final production?, final gridImport?, final gridExport?, final batteryCharge?, final batteryDischarge?) =>
      EnergySlot(
        production: production,
        gridImport: gridImport,
        gridExport: gridExport,
        batteryCharge: batteryCharge,
        batteryDischarge: batteryDischarge,
      ),
    _ => null,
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
