import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_hour.dart';
import 'package:solar_monitor/core/energy/day_merge.dart';
import 'package:solar_monitor/core/energy/energy_slot.dart';
import 'package:solar_monitor/core/energy/energy_summary.dart';
import 'package:solar_monitor/core/energy/savings.dart';

final _day = DateTime(2026, 7, 1);

EnergySlot _slot({
  int hour = 12,
  double production = 0,
  double gridImport = 0,
  double gridExport = 0,
  double charge = 0,
  double discharge = 0,
}) =>
    EnergySlot(
      start: DateTime(2026, 7, 1, hour),
      production: production,
      gridImport: gridImport,
      gridExport: gridExport,
      batteryCharge: charge,
      batteryDischarge: discharge,
    );

FoxDayReport _report({List<double?>? gridImport, List<double?>? discharge}) => FoxDayReport(
      gridImport: gridImport ?? List.filled(24, 0.5),
      gridExport: List.filled(24, 0),
      batteryCharge: List.filled(24, 0),
      batteryDischarge: discharge ?? List.filled(24, 0),
      load: List.filled(24, 0.5),
      production: List.filled(24, 0),
    );

List<SiteEnergyHour> _production(Map<int, double?> byHour) => [
      for (final MapEntry(key: hour, value: kwh) in byHour.entries)
        SiteEnergyHour(start: DateTime(2026, 7, 1, hour), production: kwh),
    ];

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

  group('mergeDay', () {
    test('takes production from SolarEdge and the rest from FoxESS', () {
      final merged = mergeDay(_day, _production({for (var h = 0; h < 24; h++) h: 1.0}), _report());

      expect(merged.slots, hasLength(24));
      expect(merged.slots.first.production, 1);
      expect(merged.slots.first.gridImport, 0.5);
      expect(merged.slots.first.consumption, 1.5);
      expect(merged.missingHours, isEmpty);
    });

    test('lists an hour as missing instead of counting it as zero', () {
      final merged = mergeDay(
        _day,
        _production({for (var h = 0; h < 23; h++) h: h == 12 ? null : 0.0}),
        _report(gridImport: [null, ...List.filled(23, 0.5)]),
      );

      expect(merged.missingHours, [0, 12, 23]);
      expect(merged.slots, hasLength(21));
    });

    test('adds up readings that fall in the same hour and ignores other days', () {
      final merged = mergeDay(
        _day,
        [
          ..._production({10: 1}),
          ..._production({10: 2}),
          SiteEnergyHour(start: DateTime(2026, 7, 2, 10), production: 50),
        ],
        _report(),
      );

      expect(merged.slots.single.production, 3);
    });
  });

  group('clock changes', () {
    test('does not expect the hour that the spring change skips', () {
      final day = DateTime(2027, 3, 28);
      final hours = hoursOf(day);
      final merged = mergeDay(
        day,
        [for (final h in hours) SiteEnergyHour(start: DateTime(2027, 3, 28, h), production: 1)],
        _report(),
      );

      expect(hours, hasLength(23));
      expect(hours, isNot(contains(2)));
      expect(merged.missingHours, isEmpty);
    }, skip: DateTime(2027, 3, 28, 2).hour == 2 ? 'needs a European time zone' : false);

    test('treats a repeated hour as missing when one of its readings is missing', () {
      final merged = mergeDay(
        _day,
        [
          ..._production({for (var h = 0; h < 24; h++) h: 1.0}),
          ..._production({2: null}),
        ],
        _report(),
      );

      expect(merged.missingHours, [2]);
    });
  });

  group('EnergySummary', () {
    test('totals a day and works out the two percentages', () {
      final summary = EnergySummary.of([
        _slot(production: 6, gridExport: 2, charge: 3),
        _slot(hour: 21, gridImport: 1, discharge: 2),
      ]);

      expect(summary.production, 6);
      expect(summary.consumption, 4);
      expect(summary.selfConsumed, 4);
      expect(summary.selfConsumptionRatio, closeTo(4 / 6, 1e-9));
      expect(summary.selfSufficiencyRatio, closeTo(0.75, 1e-9));
    });

    test('has no percentages when there is nothing to divide by', () {
      final summary = EnergySummary.of(const []);

      expect(summary.selfConsumptionRatio, isNull);
      expect(summary.selfSufficiencyRatio, isNull);
    });

    test('keeps percentages between 0 and 1 when the meters disagree', () {
      final summary = EnergySummary.of([_slot(production: 1, gridExport: 2, gridImport: 3)]);

      expect(summary.selfConsumptionRatio, 0);
      expect(summary.selfSufficiencyRatio, inInclusiveRange(0, 1));
    });
  });

  group('Savings', () {
    const tariff = FlatTariff(importPrice: 0.30, exportPrice: 0.10);

    test('splits savings between panels and battery', () {
      final savings = Savings.of([
        _slot(production: 6, gridExport: 2, charge: 3),
        _slot(hour: 21, gridImport: 1, discharge: 2),
      ], tariff);

      // Bought everything: 4 kWh. Panels only: export 5 kWh at noon, buy 3 in the evening.
      expect(savings.costWithoutPlant, closeTo(1.20, 1e-9));
      expect(savings.costWithoutBattery, closeTo(0.90 - 0.50, 1e-9));
      expect(savings.actualCost, closeTo(0.30 - 0.20, 1e-9));
      expect(savings.fromPanels, closeTo(0.80, 1e-9));
      expect(savings.fromBattery, closeTo(0.30, 1e-9));
      expect(savings.total, closeTo(1.10, 1e-9));
    });

    test('shows a loss when the battery is charged from the grid for nothing', () {
      final savings = Savings.of([_slot(gridImport: 2, charge: 2)], tariff);

      expect(savings.fromBattery, closeTo(-0.60, 1e-9));
    });
  });
}
