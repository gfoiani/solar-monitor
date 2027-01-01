import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/energy/energy_slot.dart';
import 'package:solar_monitor/core/energy/energy_summary.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';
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
}) =>
    EnergySlot(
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
            solar: [..._production(_allHours(1)), ..._production({2: second})],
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
      final energy =
          PeriodEnergy.merge(_day, solar: _production(_allHours(1)), fox: null, now: _later);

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
      expect(summary.usedDirectly + summary.batteryCharge + summary.gridExport, closeTo(6, 1e-9));
      expect(summary.usedDirectly + summary.batteryDischarge + summary.gridImport, closeTo(4, 1e-9));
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
        EnergySummary.of([
          _slot(production: 6, gridExport: 2, charge: 3),
          _slot(gridImport: 1, discharge: 2),
        ]),
        prices,
      );

      // Without the plant: buy 4 kWh. In fact: buy 1 and sell 2.
      expect(savings.costWithoutPlant, closeTo(1.20, 1e-9));
      expect(savings.actualCost, closeTo(0.10, 1e-9));
      expect(savings.total, closeTo(1.10, 1e-9));
      // The battery avoided buying 2 kWh and gave up selling 3.
      expect(savings.fromBattery, closeTo(0.30, 1e-9));
      expect(savings.fromPanels, closeTo(0.80, 1e-9));
    });

    test('shows a loss when the battery gives back too little', () {
      final savings = Savings.of(EnergySummary.of([_slot(production: 5, charge: 5)]), prices);

      expect(savings.fromBattery, closeTo(-0.50, 1e-9));
    });
  });
}
