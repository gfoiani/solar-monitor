import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/config/parse_day.dart';

void main() {
  test('reads an ISO date', () {
    expect(parseDay('2026-12-31'), DateTime(2026, 12, 31));
  });

  test('rejects other formats and days that do not exist', () {
    for (final text in ['31/12/2026', '2026-1-1', '2026-02-31', '2026-13-01', '']) {
      expect(parseDay(text), isNull, reason: text);
    }
  });
}
