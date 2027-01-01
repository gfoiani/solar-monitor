import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/providers.dart';

void main() {
  late ProviderContainer container;
  final now = DateTime(2026, 7, 15, 12);

  PeriodNotifier notifier() => container.read(historyPeriodProvider.notifier);
  Period shown() => container.read(historyPeriodProvider);

  setUp(() => container = ProviderContainer.test(overrides: [clockProvider.overrideWithValue(() => now)]));

  test('a month seen by week and back is the same month', () {
    notifier().select(Period.month(DateTime(2026, 3)));
    notifier().changeKind(PeriodKind.week);
    expect(shown().start, DateTime(2026, 2, 23));

    notifier().changeKind(PeriodKind.month);
    expect(shown(), Period.month(DateTime(2026, 3)));
  });

  test('a year seen by week and back is the same year', () {
    notifier().select(Period.year(DateTime(2025)));
    notifier().changeKind(PeriodKind.week);
    notifier().changeKind(PeriodKind.year);

    expect(shown(), Period.year(DateTime(2025)));
  });

  test('from the current year it goes to the current month', () {
    notifier().select(Period.year(DateTime(2025)));
    notifier().select(Period.year(now));
    notifier().changeKind(PeriodKind.month);

    expect(shown(), Period.month(now));
  });

  test('remembers the date picked inside a week', () {
    notifier().changeKind(PeriodKind.week);
    notifier().goTo(DateTime(2026, 7, 2));
    expect(shown().start, DateTime(2026, 6, 29));

    notifier().changeKind(PeriodKind.month);
    expect(shown(), Period.month(DateTime(2026, 7)));
  });

  test('never goes before the first data', () {
    notifier().select(Period.week(firstDataDate));
    expect(shown().start, DateTime(2019, 12, 30));
    expect(earlierThan(shown()), isNull);

    notifier().changeKind(PeriodKind.year);
    expect(shown(), Period.year(firstDataDate));
    expect(earlierThan(shown()), isNull);
  });
}
