import '../core/energy/period.dart';

const unknownText = 'n.d.';

const _months = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', //
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];
const _weekdays = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];

// From here on decimals are noise.
const _wholeFrom = 100;

const _priceDecimals = 6;

String formatKwh(double? value) =>
    value == null ? unknownText : '${formatNumber(value, value.abs() >= _wholeFrom ? 0 : 1)} kWh';

String formatKw(double? value) => value == null ? unknownText : '${formatNumber(value, 1)} kW';

String formatEuro(double value) => '${formatNumber(value, 2)} €';

/// A price per kWh with all its decimals, which bills carry up to the sixth, but at least two.
String formatPrice(double value) {
  final text = formatNumber(value, _priceDecimals);
  return text.replaceFirst(RegExp(r'0{1,4}$'), '');
}

String formatPercent(double? ratio) => ratio == null ? unknownText : '${(ratio * 100).round()}%';

/// Decimal comma, dots between thousands and a real minus sign.
String formatNumber(double value, int decimals) {
  final parts = value.abs().toStringAsFixed(decimals).split('.');
  final whole = parts.first.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  final isZero = parts.every((p) => int.parse(p) == 0);
  return '${value < 0 && !isZero ? '−' : ''}${[whole, ...parts.skip(1)].join(',')}';
}

double? parseDecimal(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

String formatPeriod(Period period) => switch (period.kind) {
      PeriodKind.day => '${_weekdays[period.start.weekday - 1]} ${formatDayMonth(period.start)} ${period.start.year}',
      PeriodKind.week => _dayRange(period.buckets.first, period.buckets.last),
      PeriodKind.month => '${_months[period.start.month - 1]} ${period.start.year}',
      PeriodKind.year => '${period.start.year}',
    };

/// Says the month and the year only once when they are the same.
String _dayRange(DateTime first, DateTime last) {
  final start = switch ((first.year == last.year, first.month == last.month)) {
    (true, true) => '${first.day}',
    (true, false) => formatDayMonth(first),
    (false, _) => '${formatDayMonth(first)} ${first.year}',
  };
  return '$start – ${formatDayMonth(last)} ${last.year}';
}

/// The full name of one step of [kind], for tables and tooltips.
String formatBucket(PeriodKind kind, DateTime bucket) => switch (kind) {
      PeriodKind.day => 'ore ${bucket.hour}',
      PeriodKind.week => '${_weekdays[bucket.weekday - 1]} ${bucket.day}',
      PeriodKind.month => formatDayMonth(bucket),
      PeriodKind.year => _months[bucket.month - 1],
    };

/// The short name of one step, for the axis of a chart.
String formatAxis(PeriodKind kind, DateTime bucket) => switch (kind) {
      PeriodKind.day => '${bucket.hour}',
      PeriodKind.week => _weekdays[bucket.weekday - 1].substring(0, 3),
      PeriodKind.month => '${bucket.day}',
      PeriodKind.year => _months[bucket.month - 1][0].toUpperCase(),
    };

String formatTime(DateTime time) => '${_two(time.hour)}:${_two(time.minute)}';

/// '15 luglio alle 09:05'
String formatDayTime(DateTime time) => '${formatDayMonth(time)} alle ${formatTime(time)}';

String formatDayMonth(DateTime date) => '${date.day} ${_months[date.month - 1]}';
String _two(int value) => '$value'.padLeft(2, '0');
