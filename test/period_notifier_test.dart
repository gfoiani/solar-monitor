import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/providers.dart';

void main() {
  late ProviderContainer container;
  late DateTime now;

  PeriodNotifier notifier() => container.read(historyPeriodProvider.notifier);
  Period shown() => container.read(historyPeriodProvider);

  setUp(() {
    now = DateTime(2026, 7, 15, 12);
    container = ProviderContainer.test(overrides: [clockProvider.overrideWithValue(() => now)]);
  });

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

  group('coming back after a while', () {
    test('the current month becomes the new one', () {
      final savings = container.read(savingsPeriodProvider.notifier);
      now = DateTime(2026, 8, 2);
      savings.catchUp();

      expect(container.read(savingsPeriodProvider), Period.month(DateTime(2026, 8)));
    });

    test('yesterday, shown at the start, moves on too', () {
      expect(shown(), Period.day(DateTime(2026, 7, 14)));
      now = DateTime(2026, 7, 20);
      notifier().catchUp();

      expect(shown(), Period.day(DateTime(2026, 7, 19)));
    });

    test('a period chosen in the past stays', () {
      notifier().select(Period.month(DateTime(2026, 3)));
      now = DateTime(2026, 9);
      notifier().catchUp();

      expect(shown(), Period.month(DateTime(2026, 3)));
    });

    test('a date picked in the calendar stays, even in the current month', () {
      notifier().changeKind(PeriodKind.month);
      notifier().goTo(DateTime(2026, 7, 3));
      now = DateTime(2026, 8, 2);
      notifier().catchUp();

      expect(shown(), Period.month(DateTime(2026, 7)));
    });

    test('today picked in the calendar moves on', () {
      notifier().goTo(DateTime(2026, 7, 15));
      now = DateTime(2026, 7, 16);
      notifier().catchUp();

      expect(shown(), Period.day(DateTime(2026, 7, 16)));
    });
  });
}
