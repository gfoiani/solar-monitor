import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/period.dart';

void main() {
  test('starts at the beginning of the day, month or year', () {
    final moment = DateTime(2026, 7, 15, 13, 40);

    expect(Period.day(moment).start, DateTime(2026, 7, 15));
    expect(Period.month(moment).start, DateTime(2026, 7));
    expect(Period.year(moment).start, DateTime(2026));
  });

  test('moves across month and year ends', () {
    expect(Period.day(DateTime(2026, 12, 31)).next, Period.day(DateTime(2027)));
    expect(Period.month(DateTime(2026)).previous, Period.month(DateTime(2025, 12)));
    expect(Period.year(DateTime(2026)).next.start, DateTime(2027));
  });

  test('has one bucket per hour, day or month', () {
    expect(Period.day(DateTime(2026, 7)).buckets, hasLength(24));
    expect(Period.month(DateTime(2028, 2)).buckets, hasLength(29));
    expect(Period.year(DateTime(2026)).buckets.last, DateTime(2026, 12));
  });

  test('skips the hour that the spring change removes', () {
    final hours = Period.day(DateTime(2027, 3, 28)).buckets.map((b) => b.hour);

    expect(hours, hasLength(23));
    expect(hours, isNot(contains(2)));
  }, skip: DateTime(2027, 3, 28, 2).hour == 2 ? 'needs a European time zone' : false);

  test('knows whether it is going on, over or still to come', () {
    final month = Period.month(DateTime(2026, 7));

    expect(month.isOngoing(DateTime(2026, 7, 31, 23, 59)), isTrue);
    expect(month.isOngoing(DateTime(2026, 8)), isFalse);
    expect(month.next.isFuture(DateTime(2026, 7, 31)), isTrue);
  });

  test('finds the bucket of a moment', () {
    final moment = DateTime(2026, 7, 15, 13, 40);

    expect(Period.day(moment).bucketOf(moment), DateTime(2026, 7, 15, 13));
    expect(Period.month(moment).bucketOf(moment), DateTime(2026, 7, 15));
    expect(Period.year(moment).bucketOf(moment), DateTime(2026, 7));
  });

  test('equal periods share one key and day, month and year differ', () {
    expect(Period.day(DateTime(2026, 1, 1, 5)), Period.day(DateTime(2026)));
    expect({
      Period.day(DateTime(2026)).key,
      Period.month(DateTime(2026)).key,
      Period.year(DateTime(2026)).key,
    }, hasLength(3));
  });

  test('a week runs from Monday to Sunday, across months and years', () {
    final week = Period.week(DateTime(2027, 1, 1, 18));

    expect(week.start, DateTime(2026, 12, 28));
    expect(week.buckets, hasLength(7));
    expect(week.buckets.last, DateTime(2027, 1, 3));
    expect(week.end, DateTime(2027, 1, 4));
    expect(week.previous.start, DateTime(2026, 12, 21));
    expect(week.bucketOf(DateTime(2026, 12, 30, 9)), DateTime(2026, 12, 30));
    expect(Period.week(DateTime(2027, 1, 3)), week, reason: 'Sunday closes the week');
  });

  test('a week keeps seven days when the clocks change', () {
    expect(Period.week(DateTime(2027, 3, 28)).buckets.map((d) => d.day), [22, 23, 24, 25, 26, 27, 28]);
  });

  test('knows the months it touches', () {
    expect(Period.week(DateTime(2027, 1, 1)).months, [Period.month(DateTime(2026, 12)), Period.month(DateTime(2027))]);
    expect(Period.week(DateTime(2026, 7, 15)).months, [Period.month(DateTime(2026, 7))]);
  });
}
