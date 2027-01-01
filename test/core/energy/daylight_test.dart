import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/daylight.dart';

void main() {
  // In UTC: Italy is one hour ahead in winter and two in summer.
  test('winter nights are dark and days are not', () {
    for (final hour in [0, 4, 6, 16, 20, 23]) {
      expect(isDarkHour(DateTime.utc(2026, 12, 31, hour)), isTrue, reason: '$hour UTC');
    }
    for (final hour in [8, 9, 11, 14]) {
      expect(isDarkHour(DateTime.utc(2026, 12, 31, hour)), isFalse, reason: '$hour UTC');
    }
  });

  test('summer days are longer', () {
    expect(isDarkHour(DateTime.utc(2026, 6, 21, 5)), isFalse);
    expect(isDarkHour(DateTime.utc(2026, 6, 21, 16)), isFalse);
    expect(isDarkHour(DateTime.utc(2026, 6, 21, 20)), isTrue);
    expect(isDarkHour(DateTime.utc(2026, 6, 21, 1)), isTrue);
  });
}
