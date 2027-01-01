import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/currency.dart';

void main() {
  test('is found by its code', () {
    expect(Currency.ofCode('CHF'), Currency.chf);
    expect(Currency.ofCode('XXX'), isNull);
    expect(Currency.ofCode(null), isNull);
  });

  test('every code is an ISO one, and only once', () {
    final codes = Currency.values.map((c) => c.code);
    expect(codes, everyElement(matches(RegExp(r'^[A-Z]{3}$'))));
    expect(codes.toSet(), hasLength(Currency.values.length));
  });

  test('every example is a price the form accepts', () {
    for (final currency in Currency.values) {
      expect(currency.exampleBuy, lessThanOrEqualTo(currency.maxPrice), reason: currency.code);
      expect(currency.exampleSell, lessThan(currency.exampleBuy), reason: currency.code);
    }
  });
}
