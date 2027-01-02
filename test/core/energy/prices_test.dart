import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';
import 'package:solar_monitor/core/energy/prices.dart';
import 'package:solar_monitor/core/energy/savings.dart';

import '../../fixtures.dart';

const _old = EnergyPrices(buy: 0.20, sell: 0.05);
const _new = EnergyPrices(buy: 0.30, sell: 0.10);

void main() {
  final january = DateTime(2027);
  final history = PriceList.single(_old).withEntry(PriceEntry(from: january, prices: _new));

  /// Every step makes 101 kWh and sells 1: the house and the inverter use 100.
  PeriodEnergy energyOf(Period period) => PeriodEnergy.merge(
    period,
    solar: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 101)],
    fox: foxReport(length: period.length, gridExport: 1),
    now: DateTime(2028, 6),
  );

  double inverterKwh(DateTime from, DateTime to) => 0.05 * to.difference(from).inHours;
  final firstHalf = inverterKwh(DateTime(2026), DateTime(2026, 7));
  final secondHalf = inverterKwh(DateTime(2026, 7), january);

  group('PriceList', () {
    test('a new price holds from its month on, and the earlier months keep the old one', () {
      expect(history.at(DateTime(2026, 12, 31, 23)), _old);
      expect(history.at(january), _new);
    });

    test('the last price holds until another one is added', () {
      expect(history.at(DateTime(2035, 8, 4)), _new);
    });

    test('the first price also covers everything before it', () {
      expect(PriceList.of([PriceEntry(from: january, prices: _old)])?.at(DateTime(2021)), _old);
    });

    test('keeps the entries in order, whatever the order they come in', () {
      final list = history.withEntry(PriceEntry(from: DateTime(2026, 3), prices: const EnergyPrices(buy: 1, sell: 1)));

      expect(list.entries.map((e) => e.prices.buy), [0.20, 1, 0.30]);
      expect(list.at(DateTime(2026, 5)).buy, 1);
    });

    test('a second price for the same month takes the place of the first', () {
      final list = history.withEntry(PriceEntry(from: DateTime(2027, 1, 20), prices: _old));

      expect(list.entries, hasLength(2));
      expect(list.at(january), _old);
    });

    test('removing a price gives its months to the one before, or to the next if it was the first', () {
      expect(history.without(history.entries.last)?.at(january), _old);
      expect(history.without(history.entries.first)?.at(DateTime(2025)), _new);
      expect(PriceList.single(_old).without(PriceList.single(_old).entries.single), isNull);
    });

    test('knows when a price stops', () {
      expect(history.endOf(history.entries.first), january);
      expect(history.endOf(history.entries.last), isNull);
    });
  });

  group('Savings over time', () {
    test('a year across a change uses each month its own price', () {
      final list = PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 7), prices: _new));

      expect(
        Savings.over(energyOf(Period.year(DateTime(2026))), list)?.total,
        closeTo((600 - firstHalf) * 0.20 + 6 * 0.05 + (600 - secondHalf) * 0.30 + 6 * 0.10, 1e-9),
      );
    });

    test('adding a price does not change the months before it', () {
      final december = energyOf(Period.month(DateTime(2026, 12)));

      expect(
        Savings.over(december, history)?.total,
        closeTo(Savings.over(december, PriceList.single(_old))!.total, 1e-9),
      );
    });

    test('the months of a year add up to the year', () {
      final list = PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 7), prices: _new));
      final year = Period.year(DateTime(2026));
      // The same energy, read by day and by month.
      final byMonth = year.buckets
          .map((m) {
            final month = Period.month(m);
            return Savings.over(energyOf(month), list)!.total;
          })
          .reduce((a, b) => a + b);

      expect(
        byMonth,
        closeTo((18100 - firstHalf) * 0.20 + 181 * 0.05 + (18400 - secondHalf) * 0.30 + 184 * 0.10, 1e-9),
      );
    });

    test('has nothing to say when the flows are unknown', () {
      final energy = PeriodEnergy.merge(Period.year(DateTime(2026)), solar: const [], fox: null, now: DateTime(2028));

      expect(Savings.over(energy, history), isNull);
    });
  });
}
