import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/production_history.dart';

/// 10 kWh a month in 2024, 20 in 2025, 30 in 2026, from 25 February 2024.
ProductionHistory _history({Map<DateTime, double?> changes = const {}}) => ProductionHistory(
  since: DateTime(2024, 2, 25),
  months: {
    for (final year in [2024, 2025, 2026])
      for (var month = 1; month <= 12; month++) DateTime(year, month): (year - 2023) * 10.0,
    DateTime(2024): 0,
    ...changes,
  },
);

void main() {
  final now = DateTime(2026, 7, 15);

  test('a year stands next to the others, without the months to come', () {
    final years = _history().compare(Period.year(DateTime(2026)), now);

    expect(years.map((y) => y.period.start.year), [2024, 2025, 2026]);
    expect(years.map((y) => y.kwh), [110, 240, 210]);
    expect(years.map((y) => y.coverage), [Coverage.partial, Coverage.whole, Coverage.ongoing]);
  });

  test('a month stands next to the same month of the other years', () {
    final years = _history().compare(Period.month(DateTime(2025, 2)), now);

    expect(years.map((y) => y.period), [
      for (final year in [2024, 2025, 2026]) Period.month(DateTime(year, 2)),
    ]);
    expect(years.map((y) => y.kwh), [10, 20, 30]);
    expect(years.map((y) => y.coverage), [Coverage.partial, Coverage.whole, Coverage.whole]);
  });

  test('a month before the first reading is left out, not zero', () {
    final years = _history().compare(Period.month(DateTime(2026)), now);

    expect(years.map((y) => y.period.start.year), [2025, 2026]);
  });

  test('a month to come is left out', () {
    final years = _history().compare(Period.month(DateTime(2025, 12)), now);

    expect(years.map((y) => y.period.start.year), [2024, 2025]);
  });

  test('a year with a month nobody reported is partial', () {
    final history = _history(changes: {DateTime(2025, 3): null});
    final year = history.compare(Period.year(DateTime(2025)), now)[1];

    expect(year.kwh, 220);
    expect(year.coverage, Coverage.partial);
    expect(history.compare(Period.month(DateTime(2025, 3)), now).map((y) => y.period.start.year), [2024, 2026]);
  });

  test('a copy knows only what had happened when it was read', () {
    final readAt = DateTime(2026, 6, 10);
    final junes = _history().compare(Period.month(DateTime(2026, 6)), readAt);

    expect(junes.last.coverage, Coverage.ongoing);
    expect(changeFromYearBefore(junes, 2026), isNull);
    expect(_history().compare(Period.month(DateTime(2026, 7)), readAt).map((y) => y.period.start.year), [2024, 2025]);
  });

  test('days and weeks have nothing to be compared with', () {
    expect(_history().compare(Period.day(DateTime(2025, 3, 2)), now), isEmpty);
    expect(_history().compare(Period.week(DateTime(2025, 3, 2)), now), isEmpty);
  });

  group('change from the year before', () {
    test('is a part of the year before', () {
      expect(changeFromYearBefore(_history().compare(Period.month(DateTime(2026, 5)), now), 2026), 0.5);
    });

    test('is unknown unless both are whole', () {
      final years = _history().compare(Period.year(DateTime(2026)), now);

      expect(changeFromYearBefore(years, 2026), isNull, reason: '2026 is going on');
      expect(changeFromYearBefore(years, 2025), isNull, reason: '2024 is partial');
      expect(changeFromYearBefore(years, 2024), isNull, reason: 'there is nothing before');
    });
  });

  test('comes back the same from storage', () {
    final history = _history(changes: {DateTime(2025, 3): null});
    final copy = ProductionHistory.fromJson(history.toJson());

    expect(copy.since, history.since);
    expect(copy.months, history.months);
  });
}
