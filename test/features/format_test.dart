import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/currency.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/shared/format.dart';

import '../l10n/formats.dart';

void main() {
  final italian = formatsIn('it', 'IT');
  final british = formatsIn('en', 'GB');
  final american = formatsIn('en', 'US');
  final german = formatsIn('de', 'DE');
  final french = formatsIn('fr', 'FR');

  test('writes numbers the Italian way', () {
    expect(italian.kwh(3.14), '3,1 kWh');
    expect(italian.kwh(4321.6), '4.322 kWh');
    expect(italian.kwh(null), 'n.d.');
    expect(italian.kw(0.349), '0,3 kW');
    expect(italian.money(1234.5, Currency.eur), '1.234,50 €');
    expect(italian.money(-3.2, Currency.eur), '−3,20 €');
    expect(italian.percent(0.754), '75%');
  });

  test('never writes a minus before zero', () {
    expect(italian.money(-0.001, Currency.eur), '0,00 €');
    expect(italian.number(-0.04, 1), '0,0');
  });

  test('numbers follow the language', () {
    expect(british.kwh(4321.6), '4,322 kWh');
    expect(british.kwh(null), 'n/a');
    expect(german.kwh(4321.6), '4.322 kWh');
    expect(french.kwh(3.14), '3,1 kWh');
    expect(german.percent(0.754), '75 %');
  });

  test('numbers follow the country of the phone too', () {
    expect(formatsIn('de', 'CH').number(1234.5, 2), "1'234.50");
  });

  test('a country without formats of its own uses those of the language', () {
    expect(formatsIn('en', 'IT').dayMonth(DateTime(2026, 7, 15)), '15 July');
    expect(formatsIn('es', 'XX').number(1234.5, 1), '1.234,5');
  });

  test('the currency stands where the language wants it', () {
    expect(italian.money(1234.5, Currency.chf), '1.234,50 CHF');
    expect(british.money(1234.5, Currency.gbp), '£1,234.50');
    expect(british.money(-3.2, Currency.gbp), '−£3.20');
    expect(british.money(1234.5, Currency.chf), 'CHF 1,234.50');
    expect(german.money(1234.5, Currency.eur), '1.234,50 €');
    expect(formatsIn('pt', 'BR').money(1234.5, Currency.brl), 'R\$ 1.234,50');
  });

  test('a currency without cents shows none, except in a price', () {
    expect(italian.money(1234.5, Currency.huf), '1.235 Ft');
    expect(italian.price(38.5), '38,50');
  });

  test('a price keeps all its decimals, and at least two', () {
    expect(italian.price(0.256789), '0,256789');
    expect(italian.price(0.2), '0,20');
    expect(british.price(0.25), '0.25');
  });

  test('names periods in Italian', () {
    expect(italian.period(Period.day(DateTime(2026, 7, 15))), 'mercoledì 15 luglio 2026');
    expect(italian.period(Period.month(DateTime(2026, 7))), 'luglio 2026');
    expect(italian.period(Period.year(DateTime(2026))), '2026');
  });

  test('names periods in the other languages', () {
    final day = Period.day(DateTime(2026, 7, 15));
    expect(british.period(day), 'Wednesday, 15 July 2026');
    expect(american.period(day), 'Wednesday, July 15, 2026');
    expect(german.period(day), 'Mittwoch, 15. Juli 2026');
    expect(french.period(day), 'mercredi 15 juillet 2026');
    expect(german.period(Period.month(DateTime(2026, 7))), 'Juli 2026');
  });

  test('reads a price with a comma or a dot', () {
    expect(parseDecimal('0,25'), 0.25);
    expect(parseDecimal(' 0.25 '), 0.25);
    expect(parseDecimal('abc'), isNull);
    expect(parseDecimal('NaN'), isNull);
  });

  test('names a week by its first and last day', () {
    expect(italian.period(Period.week(DateTime(2026, 7, 15))), '13 – 19 luglio 2026');
    expect(italian.period(Period.week(DateTime(2026, 10, 1))), '28 settembre – 4 ottobre 2026');
    expect(italian.period(Period.week(DateTime(2027))), '28 dicembre 2026 – 3 gennaio 2027');
    expect(german.period(Period.week(DateTime(2026, 7, 15))), '13. – 19. Juli 2026');
    expect(american.period(Period.week(DateTime(2026, 7, 15))), 'July 13 – July 19, 2026');
  });

  test('names the steps of a chart', () {
    expect(italian.bucket(PeriodKind.day, DateTime(2026, 7, 13, 9)), 'ore 9');
    expect(italian.bucket(PeriodKind.week, DateTime(2026, 7, 13)), 'lunedì 13');
    expect(italian.bucket(PeriodKind.month, DateTime(2026, 7, 13)), '13 luglio');
    expect(italian.bucket(PeriodKind.year, DateTime(2026, 7)), 'luglio');
    expect(british.bucket(PeriodKind.week, DateTime(2026, 7, 13)), 'Monday 13');
    expect(italian.axis(PeriodKind.week, DateTime(2026, 7, 13)), 'lun');
    expect(italian.axis(PeriodKind.year, DateTime(2026, 7)), 'L');
    expect(italian.axis(PeriodKind.day, DateTime(2026, 7, 13, 18)), '18');
    expect(italian.axis(PeriodKind.month, DateTime(2026, 7, 13)), '13');
  });

  test('says day and time', () {
    expect(italian.dayTime(DateTime(2026, 7, 15, 9, 5)), '15 luglio alle 09:05');
    expect(british.dayTime(DateTime(2026, 7, 15, 9, 5)), '15 July at 09:05');
  });

  test('the days on the axis are short in every language', () {
    for (final (language, region) in [
      ('it', 'IT'),
      ('en', 'GB'),
      ('de', 'DE'),
      ('fr', 'FR'),
      ('es', 'ES'),
      ('pt', 'PT'),
    ]) {
      final formats = formatsIn(language, region);
      for (var day = 13; day < 20; day++) {
        expect(formats.axis(PeriodKind.week, DateTime(2026, 7, day)).length, lessThanOrEqualTo(4), reason: language);
      }
    }
    expect(formatsIn('pt', 'PT').axis(PeriodKind.week, DateTime(2026, 7, 18)), 'sáb');
  });

  test('a limit in money has no decimals, and its symbol where the language puts it', () {
    expect(formatsIn('en', 'GB').wholeMoney(2, Currency.gbp), '£2');
    expect(formatsIn('it', 'IT').wholeMoney(500, Currency.huf), '500 Ft');
  });

  test('minus zero is zero', () {
    expect(parseDecimal('-0')!.isNegative, isFalse);
  });

  test('a figure of the plant keeps the decimals it has', () {
    final formats = formatsIn('it');
    expect(formats.exactKw(5.25), '5,25 kW');
    expect(formats.exactKw(3), '3 kW');
    expect(formats.exactKwh(10.24), '10,24 kWh');
    expect(formats.exactKwh(null), 'n.d.');
  });

  test('a change always has its sign, but not a zero', () {
    final formats = formatsIn('it');
    expect(
      [
        for (final ratio in [0.04, -0.21, 0.004, -0.004]) formats.change(ratio),
      ],
      ['+4%', '−21%', '0%', '0%'],
    );
  });

  test('a date follows the language', () {
    final day = DateTime(2021, 5, 14);
    expect(formatsIn('it').date(day), '14 maggio 2021');
    expect(formatsIn('en', 'US').date(day), 'May 14, 2021');
    expect(formatsIn('it').date(null), 'n.d.');
  });
}
