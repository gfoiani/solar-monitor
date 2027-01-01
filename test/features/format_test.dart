import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/shared/format.dart';

void main() {
  test('writes numbers the Italian way', () {
    expect(formatKwh(3.14), '3,1 kWh');
    expect(formatKwh(4321.6), '4.322 kWh');
    expect(formatKwh(null), 'n.d.');
    expect(formatEuro(1234.5), '1.234,50 €');
    expect(formatEuro(-3.2), '−3,20 €');
    expect(formatPercent(0.754), '75%');
  });

  test('names periods in Italian', () {
    expect(formatPeriod(Period.day(DateTime(2026, 7, 15))), 'mercoledì 15 luglio 2026');
    expect(formatPeriod(Period.month(DateTime(2026, 7))), 'luglio 2026');
    expect(formatPeriod(Period.year(DateTime(2026))), '2026');
  });

  test('reads a price with a comma or a dot', () {
    expect(parseDecimal('0,25'), 0.25);
    expect(parseDecimal(' 0.25 '), 0.25);
    expect(parseDecimal('abc'), isNull);
    expect(parseDecimal('NaN'), isNull);
  });

  test('names a week by its first and last day', () {
    expect(formatPeriod(Period.week(DateTime(2026, 7, 15))), '13 – 19 luglio 2026');
    expect(formatPeriod(Period.week(DateTime(2026, 10, 1))), '28 settembre – 4 ottobre 2026');
    expect(formatPeriod(Period.week(DateTime(2027))), '28 dicembre 2026 – 3 gennaio 2027');
    expect(formatBucket(PeriodKind.week, DateTime(2026, 7, 13)), 'lunedì 13');
    expect(formatAxis(PeriodKind.week, DateTime(2026, 7, 13)), 'lun');
  });
}
