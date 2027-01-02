import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/energy/energy_slot.dart';
import 'package:solar_monitor/core/energy/energy_summary.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';
import 'package:solar_monitor/core/energy/prices.dart';
import 'package:solar_monitor/core/energy/savings.dart';

import '../../fixtures.dart';

final _day = Period.day(DateTime(2026, 7, 1));
final _later = DateTime(2026, 8);

EnergySlot _slot({
  double production = 0,
  double gridImport = 0,
  double gridExport = 0,
  double charge = 0,
  double discharge = 0,
}) => EnergySlot(
  production: production,
  gridImport: gridImport,
  gridExport: gridExport,
  batteryCharge: charge,
  batteryDischarge: discharge,
);

List<SiteEnergyReading> _production(Map<int, double?> byHour) => [
  for (final MapEntry(key: hour, value: kwh) in byHour.entries)
    SiteEnergyReading(start: DateTime(2026, 7, 1, hour), production: kwh),
];

Map<int, double?> _allHours(double? value) => {for (var h = 0; h < 24; h++) h: value};

void main() {
  group('EnergySlot', () {
    test('works out consumption from every flow', () {
      final slot = _slot(production: 4, gridImport: 0.5, gridExport: 1, charge: 2, discharge: 0.3);

      expect(slot.consumption, closeTo(1.8, 1e-9));
      expect(slot.imbalance, 0);
    });

    test('does not report negative consumption, but keeps the mismatch visible', () {
      final slot = _slot(production: 1, gridExport: 1.4);

      expect(slot.consumption, 0);
      expect(slot.imbalance, closeTo(0.4, 1e-9));
    });
  });

  group('PeriodEnergy', () {
    test('takes production from SolarEdge and the rest from FoxESS', () {
      final energy = PeriodEnergy.merge(
        _day,
        solar: _production(_allHours(1)),
        fox: foxReport(gridImport: 0.5),
        now: _later,
      );

      expect(energy.buckets, hasLength(24));
      expect(energy.buckets.first.slot?.consumption, 1.5);
      expect(energy.summary?.consumption, 36);
      expect(energy.gaps, isEmpty);
    });

    test('lists an hour as a gap instead of counting it as zero', () {
      final energy = PeriodEnergy.merge(
        _day,
        solar: _production({..._allHours(0), 12: null}..remove(23)),
        fox: foxReport(gridImport: 0.5, unknown: {0}),
        now: _later,
      );

      expect(energy.gaps.map((g) => g.hour), [0, 12, 23]);
      expect(energy.buckets.where((b) => b.slot != null), hasLength(21));
    });

    test('ignores readings of other days', () {
      final energy = PeriodEnergy.merge(
        _day,
        solar: [SiteEnergyReading(start: DateTime(2026, 7, 2, 10), production: 50)],
        fox: null,
        now: _later,
      );

      expect(energy.production, isNull);
    });

    test('adds up a repeated hour, and treats it as a gap when one reading is missing', () {
      PeriodEnergy merge(double? second) => PeriodEnergy.merge(
        _day,
        solar: [
          ..._production(_allHours(1)),
          ..._production({2: second}),
        ],
        fox: foxReport(),
        now: _later,
      );

      expect(merge(3).buckets[2].production, 4);
      expect(merge(null).gaps.single.hour, 2);
    });

    test('does not call the hours still to come, or not yet sent, a gap', () {
      final energy = PeriodEnergy.merge(
        _day,
        solar: _production({for (var h = 0; h < 13; h++) h: 1}),
        fox: foxReport(),
        now: DateTime(2026, 7, 1, 14, 20),
      );

      expect(energy.gaps, isEmpty);
      expect(energy.knownUntil, DateTime(2026, 7, 1, 13));
      expect(energy.summary?.production, 13);
    });

    test('a hole in the middle of an ongoing day is still a gap', () {
      final energy = PeriodEnergy.merge(
        _day,
        solar: _production({for (var h = 0; h < 13; h++) h: h == 5 ? null : 1}),
        fox: foxReport(),
        now: DateTime(2026, 7, 1, 14, 20),
      );

      expect(energy.gaps.single.hour, 5);
    });

    test('keeps production when FoxESS is missing, without inventing consumption', () {
      final energy = PeriodEnergy.merge(_day, solar: _production(_allHours(1)), fox: null, now: _later);

      expect(energy.production, 24);
      expect(energy.summary, isNull);
      expect(energy.gaps, isEmpty);
    });

    test('merges a month by day', () {
      final month = Period.month(DateTime(2026, 7));
      final energy = PeriodEnergy.merge(
        month,
        solar: [for (final d in month.buckets) SiteEnergyReading(start: d, production: 10)],
        fox: foxReport(length: 31, gridImport: 1),
        now: _later,
      );

      expect(energy.summary?.consumption, 31 * 11);
    });
  });

  group('EnergySummary', () {
    final summary = EnergySummary.of([
      _slot(production: 6, gridExport: 2, charge: 3),
      _slot(gridImport: 1, discharge: 2),
    ]);

    test('totals a day and works out the two percentages', () {
      expect(summary.production, 6);
      expect(summary.consumption, 4);
      expect(summary.selfConsumptionRatio, closeTo(4 / 6, 1e-9));
      expect(summary.selfSufficiencyRatio, closeTo(0.75, 1e-9));
    });

    test('splits production and consumption into parts that add up', () {
      expect(summary.usedDirectly, closeTo(1, 1e-9));
      expect(summary.usedDirectly + summary.storedFromSun + summary.soldFromSun, closeTo(6, 1e-9));
      expect(summary.usedDirectly + summary.batteryUsed + summary.boughtForHome, closeTo(4, 1e-9));
    });

    test('a battery charged from the grid does not count as own energy', () {
      // 2 of the 5 kWh stored were bought, so only 2 of the 4 given back were a gain.
      final winter = EnergySummary.of([_slot(production: 3, gridImport: 4, charge: 5), _slot(discharge: 4)]);

      expect(winter.consumption, closeTo(6, 1e-9));
      expect(winter.usedDirectly, 0);
      expect(winter.batteryUsed, closeTo(2, 1e-9));
      expect(winter.boughtForHome, closeTo(4, 1e-9));
      expect(winter.storedFromSun, closeTo(3, 1e-9));
      expect(winter.boughtForHome / winter.consumption, closeTo(1 - winter.selfSufficiencyRatio!, 1e-9));
    });

    test('the days of a month are told apart, whatever the battery did on the others', () {
      final twoDays = EnergySummary.of([_slot(gridImport: 5, charge: 5), _slot(production: 10, discharge: 5)]);

      expect(twoDays.usedDirectly, 10);
      expect(twoDays.storedFromSun, 0);
      expect(twoDays.batteryUsed, 0);
      expect(twoDays.boughtForHome, 5);
      expect(twoDays.selfSufficiencyRatio, closeTo(10 / 15, 1e-9));
    });

    test('bought energy still in the battery was not used at home', () {
      final summary = EnergySummary.of([_slot(gridImport: 5, charge: 5), _slot(production: 10)]);

      expect(summary.usedDirectly, 10);
      expect(summary.boughtForHome, 0);
      expect(summary.selfSufficiencyRatio, 1);
    });

    test('the parts never exceed what was used, even when the meters disagree', () {
      final odd = EnergySummary.of([_slot(gridImport: 1, charge: 2, discharge: 3)]);

      expect(odd.usedDirectly + odd.batteryUsed + odd.boughtForHome, closeTo(odd.consumption, 1e-9));
    });

    test('the parts add up over steps where the meters disagree', () {
      final odd = EnergySummary.of([_slot(gridExport: 0.5), _slot(gridImport: 5, discharge: 10)]);

      expect(odd.usedDirectly + odd.batteryUsed + odd.boughtForHome, closeTo(odd.consumption, 1e-9));
    });

    test('a battery filled at night for the next day leaves only bought energy', () {
      final night = EnergySummary.of([_slot(gridImport: 8, charge: 5)]);

      expect(night.consumption, closeTo(3, 1e-9));
      expect(night.boughtForHome, closeTo(3, 1e-9));
      expect(night.batteryUsed, 0);
      expect(night.selfSufficiencyRatio, 0);
    });

    test('energy sold by the battery was not used at home', () {
      final sold = EnergySummary.of([_slot(production: 1, gridExport: 2, discharge: 3)]);

      expect(sold.soldFromSun, 1);
      expect(sold.batteryUsed, closeTo(2, 1e-9));
      expect(sold.usedDirectly + sold.batteryUsed + sold.boughtForHome, closeTo(sold.consumption, 1e-9));
    });

    test('has no percentages when there is nothing to divide by', () {
      final empty = EnergySummary.of(const []);

      expect(empty.selfConsumptionRatio, isNull);
      expect(empty.selfSufficiencyRatio, isNull);
    });

    test('keeps percentages between 0 and 1 when the meters disagree', () {
      final odd = EnergySummary.of([_slot(production: 1, gridExport: 2, gridImport: 3)]);

      expect(odd.selfConsumptionRatio, 0);
      expect(odd.selfSufficiencyRatio, inInclusiveRange(0, 1));
      expect(odd.usedDirectly, 0);
    });
  });

  group('Savings', () {
    const prices = EnergyPrices(buy: 0.30, sell: 0.10);

    test('splits savings between panels and battery', () {
      final savings = Savings.of(
        EnergySummary.of([_slot(production: 6, gridExport: 2, charge: 3), _slot(gridImport: 1, discharge: 2)]),
        prices,
        on: Duration.zero,
      );

      // Without the plant: buy 4 kWh. In fact: buy 1 and sell 2.
      expect(savings.costWithoutPlant, closeTo(1.20, 1e-9));
      expect(savings.actualCost, closeTo(0.10, 1e-9));
      expect(savings.total, closeTo(1.10, 1e-9));
      // The battery avoided buying 2 kWh and gave up selling 3.
      expect(savings.fromBattery, closeTo(0.30, 1e-9));
      expect(savings.fromPanels, closeTo(0.80, 1e-9));
    });

    test('charging the battery with bought energy saves nothing by itself', () {
      final savings = Savings.of(
        EnergySummary.of([_slot(gridImport: 5, charge: 5), _slot(discharge: 5)]),
        prices,
        on: Duration.zero,
      );

      expect(savings.total, closeTo(0, 1e-9));
      expect(savings.fromBattery, closeTo(0, 1e-9));
      expect(savings.fromPanels, closeTo(0, 1e-9));
    });

    test('a battery that did nothing saves nothing, even when the meters disagree', () {
      final savings = Savings.of(EnergySummary.of([_slot(production: 3, gridExport: 3.2)]), prices, on: Duration.zero);

      expect(savings.fromBattery, 0);
    });

    test('shows a loss when the battery gives back too little', () {
      final savings = Savings.of(EnergySummary.of([_slot(production: 5, charge: 5)]), prices, on: Duration.zero);

      expect(savings.fromBattery, closeTo(-0.50, 1e-9));
    });

    test('does not count as saved what the inverter of the battery uses for itself', () {
      // A day without sun: the house used 8.2 kWh of the 9.4 bought, and without the plant would have bought only those.
      final savings = Savings.of(EnergySummary.of([_slot(gridImport: 9.4)]), prices, on: const Duration(hours: 24));

      expect(savings.costWithoutPlant, closeTo(8.2 * 0.30, 1e-9));
      expect(savings.actualCost, closeTo(9.4 * 0.30, 1e-9));
      expect(savings.total, closeTo(-1.2 * 0.30, 1e-9));
      expect(savings.fromPanels, closeTo(0, 1e-9), reason: 'the battery bears it');
    });

    test('an inverter that was off used nothing', () {
      final savings = Savings.of(EnergySummary.of([_slot()]), prices, on: const Duration(hours: 24));

      expect(savings.total, 0);
    });

    test('the inverter cannot use more than what was consumed', () {
      final savings = Savings.of(
        EnergySummary.of([_slot(production: 5, gridExport: 4.5)]),
        prices,
        on: const Duration(hours: 24),
      );

      expect(savings.costWithoutPlant, 0);
    });

    test('counts only the hours that have passed, up to the moment of the reading', () {
      final month = Period.month(DateTime(2026, 7));
      Savings savingsAt(DateTime now, {DateTime? readAt}) => Savings.over(
        PeriodEnergy.merge(
          month,
          solar: [for (final d in month.buckets.take(2)) SiteEnergyReading(start: d, production: 0)],
          fox: foxReport(length: 31, gridImport: 10, unknown: {for (var i = 2; i < 31; i++) i}),
          now: now,
          readAt: readAt,
        ),
        PriceList.single(prices),
      )!;

      // The whole of the 1st and half of the 2nd.
      expect(savingsAt(DateTime(2026, 7, 2, 12)).total, closeTo(-1.8 * 0.30, 1e-9));
      expect(
        savingsAt(DateTime(2026, 7, 9), readAt: DateTime(2026, 7, 2, 12)).total,
        closeTo(-1.8 * 0.30, 1e-9),
        reason: 'an old copy knows nothing of the hours after it',
      );
      expect(savingsAt(DateTime(2026, 8)).total, closeTo(-2.4 * 0.30, 1e-9));
    });
  });

  group('with the totals of the day', () {
    final day = Period.day(DateTime(2026, 12, 31));
    const total = DayTotal(
      production: 1.1,
      slot: EnergySlot(production: 1.1, gridImport: 8.9, gridExport: 0, batteryCharge: 0, batteryDischarge: 0),
    );
    PeriodEnergy merge({required DayTotal? total, Set<int> unknown = const {}}) => PeriodEnergy.merge(
      day,
      solar: [for (final b in day.buckets) SiteEnergyReading(start: b, production: 0)],
      fox: foxReport(gridImport: 0.3, unknown: unknown),
      total: total,
      now: DateTime(2027, 1, 2),
    );

    test('prefers them to the sum of the hours, which are rounded down', () {
      expect(merge(total: total).production, 1.1);
      expect(merge(total: total).summary!.consumption, closeTo(10, 1e-9));
      expect(merge(total: null).summary!.consumption, closeTo(7.2, 1e-9));
    });

    test('knows that totals are complete when hours are missing', () {
      expect(merge(total: total, unknown: {3}).hasCompleteTotals, isTrue);
      expect(merge(total: null, unknown: {3}).hasCompleteTotals, isFalse);
      expect(merge(total: null).hasCompleteTotals, isTrue);
    });

    test('says how much energy the hours leave out', () {
      expect(merge(total: total).missingFromBuckets, closeTo(1.7, 1e-9), reason: 'bought: 8.9 against 7.2');
      expect(merge(total: null).missingFromBuckets, 0);
    });

    test('a flow that is missing is not hidden by another', () {
      // The hours miss 3 bought and 3 sold: consumption alone would look right.
      const sunny = DayTotal(
        production: 0,
        slot: EnergySlot(production: 0, gridImport: 10.2, gridExport: 3, batteryCharge: 0, batteryDischarge: 0),
      );

      expect(merge(total: sunny).summary!.consumption, closeTo(merge(total: null).summary!.consumption, 1e-9));
      expect(merge(total: sunny).missingFromBuckets, closeTo(3, 1e-9));
    });

    test('says when the totals of a day could only be summed from its hours', () {
      const unread = DayTotal(production: null, slot: null);

      expect(merge(total: unread).isSumOfHours, isTrue);
      expect(merge(total: total).isSumOfHours, isFalse);
      expect(merge(total: null).isSumOfHours, isFalse, reason: 'sample data has exact hours');
    });
  });
}
