import 'period.dart';

/// How much of a period the readings cover.
enum Coverage { whole, ongoing, partial }

final class YearProduction {
  const YearProduction({required this.period, required this.kwh, required this.coverage});

  /// A year, or one of its months.
  final Period period;
  final double kwh;
  final Coverage coverage;
}

/// Production of every month since the first reading, in kWh. Null where nobody said.
final class ProductionHistory {
  const ProductionHistory({required this.since, required this.months});

  factory ProductionHistory.fromJson(List<Map<String, dynamic>> json) => switch (json) {
    [{'since': final String since}, ...final months] => ProductionHistory(
      since: DateTime.parse(since),
      months: Map.unmodifiable({
        for (final item in months)
          if (item case {'month': final String month})
            DateTime.parse(month): switch (item['kwh']) {
              final num kwh => kwh.toDouble(),
              _ => null,
            },
      }),
    ),
    _ => throw const FormatException('Not a history'),
  };

  /// The first day with readings. What came before is unknown, even where it reads 0.
  final DateTime since;
  final Map<DateTime, double?> months;

  List<Map<String, Object?>> toJson() => [
    {'since': since.toIso8601String()},
    for (final MapEntry(:key, :value) in months.entries) {'month': key.toIso8601String(), 'kwh': value},
  ];

  /// [period] in every year it is known, from the oldest. Only for a month or a year.
  ///
  /// What was not over at [readAt] is not whole, however long ago that is now.
  List<YearProduction> compare(Period period, DateTime readAt) {
    if (period.kind != PeriodKind.month && period.kind != PeriodKind.year) return const [];
    final years = {for (final month in months.keys) month.year}.toList()..sort();
    return List.unmodifiable([
      for (final year in years) ?_of(Period.of(period.kind, DateTime(year, period.start.month)), readAt),
    ]);
  }

  YearProduction? _of(Period period, DateTime readAt) {
    final started = [
      for (final month in period.months)
        if (!month.isFuture(readAt) && month.end.isAfter(since)) month.start,
    ];
    final known = [for (final month in started) ?months[month]];
    if (known.isEmpty) return null;
    return YearProduction(
      period: period,
      kwh: known.reduce((a, b) => a + b),
      coverage: known.length < started.length || since.isAfter(period.start)
          ? Coverage.partial
          : period.isOngoing(readAt)
          ? Coverage.ongoing
          : Coverage.whole,
    );
  }
}

/// How much more or less [year] made than the year before, as a part of it. Null unless
/// both are whole: part of a year says nothing about the rest.
double? changeFromYearBefore(List<YearProduction> years, int year) {
  double? wholeOf(int year) =>
      years.where((y) => y.period.start.year == year && y.coverage == Coverage.whole).firstOrNull?.kwh;
  return switch ((wholeOf(year - 1), wholeOf(year))) {
    (final before?, final now?) when before > 0 => now / before - 1,
    _ => null,
  };
}
