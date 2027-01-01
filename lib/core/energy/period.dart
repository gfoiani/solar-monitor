enum PeriodKind { day, week, month, year }

/// Before this FoxESS has no reports.
final firstDataDate = DateTime(2020);

/// The period before [period], or null where the data begin.
Period? earlierThan(Period period) => period.start.isAfter(firstDataDate) ? period.previous : null;

/// The period after [period], or null if it is still to come.
Period? laterThan(Period period, DateTime now) => period.next.isFuture(now) ? null : period.next;

/// A calendar day, week, month or year, in the device's time zone, which is assumed to be
/// the plant's. Its [buckets] are the steps it is measured in: hours, days or months.
final class Period {
  const Period._(this.kind, this.start);

  Period.day(DateTime date) : this._(PeriodKind.day, DateTime(date.year, date.month, date.day));

  /// Weeks start on Monday.
  Period.week(DateTime date)
      : this._(PeriodKind.week, DateTime(date.year, date.month, date.day - (date.weekday - DateTime.monday)));
  Period.month(DateTime date) : this._(PeriodKind.month, DateTime(date.year, date.month));
  Period.year(DateTime date) : this._(PeriodKind.year, DateTime(date.year));

  factory Period.of(PeriodKind kind, DateTime date) => switch (kind) {
        PeriodKind.day => Period.day(date),
        PeriodKind.week => Period.week(date),
        PeriodKind.month => Period.month(date),
        PeriodKind.year => Period.year(date),
      };

  final PeriodKind kind;
  final DateTime start;

  Period get next => _shifted(1);
  Period get previous => _shifted(-1);

  /// The first moment after the period.
  DateTime get end => next.start;

  /// The calendar months it has days in.
  List<Period> get months => List.unmodifiable({for (final bucket in buckets) Period.month(bucket)});

  /// How many values make up this period, whatever the clock changes do.
  int get length => switch (kind) {
        PeriodKind.day => 24,
        PeriodKind.week => DateTime.daysPerWeek,
        PeriodKind.month => DateTime(start.year, start.month + 1, 0).day,
        PeriodKind.year => 12,
      };

  /// The start of every step. The day of the spring clock change has one hour less.
  List<DateTime> get buckets => List.unmodifiable([
        for (var i = 0; i < length; i++)
          if (_bucket(i) case final bucket when indexOf(bucket) == i) bucket,
      ]);

  /// The position of a bucket among the values of the period.
  int indexOf(DateTime bucket) => switch (kind) {
        PeriodKind.day => bucket.hour,
        PeriodKind.week => bucket.weekday - DateTime.monday,
        PeriodKind.month => bucket.day - 1,
        PeriodKind.year => bucket.month - 1,
      };

  DateTime bucketOf(DateTime moment) => switch (kind) {
        PeriodKind.day => DateTime(moment.year, moment.month, moment.day, moment.hour),
        PeriodKind.week || PeriodKind.month => DateTime(moment.year, moment.month, moment.day),
        PeriodKind.year => DateTime(moment.year, moment.month),
      };

  /// The first moment after [bucket].
  DateTime endOf(DateTime bucket) => switch (kind) {
        PeriodKind.day => bucket.add(const Duration(hours: 1)),
        PeriodKind.week || PeriodKind.month => DateTime(bucket.year, bucket.month, bucket.day + 1),
        PeriodKind.year => DateTime(bucket.year, bucket.month + 1),
      };

  bool isOngoing(DateTime now) => !isFuture(now) && now.isBefore(end);
  bool isFuture(DateTime now) => now.isBefore(start);

  String get key => '${kind.name}/${start.toIso8601String().substring(0, 10)}';

  DateTime _bucket(int index) => switch (kind) {
        PeriodKind.day => DateTime(start.year, start.month, start.day, index),
        PeriodKind.week || PeriodKind.month => DateTime(start.year, start.month, start.day + index),
        PeriodKind.year => DateTime(start.year, index + 1),
      };

  Period _shifted(int step) => switch (kind) {
        PeriodKind.day => Period.day(DateTime(start.year, start.month, start.day + step)),
        PeriodKind.week => Period.week(DateTime(start.year, start.month, start.day + step * DateTime.daysPerWeek)),
        PeriodKind.month => Period.month(DateTime(start.year, start.month + step)),
        PeriodKind.year => Period.year(DateTime(start.year + step)),
      };

  @override
  bool operator ==(Object other) => other is Period && other.kind == kind && other.start == start;

  @override
  int get hashCode => Object.hash(kind, start);
}
