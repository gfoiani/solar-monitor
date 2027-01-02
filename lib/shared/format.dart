import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:intl/number_symbols_data.dart';

import '../core/energy/currency.dart';
import '../core/energy/period.dart';
import '../l10n/app_localizations.dart';

// From here on decimals are noise.
const _wholeFrom = 100;

const _exactDecimals = 2;

// Bills carry prices up to the sixth.
const _priceDecimals = 6;

// 'lun.' in French.
const _longestShortName = 4;

const _minus = '−';

/// Writes numbers, amounts and dates the way the language and the country of the user do.
final class Formats {
  Formats(this.texts, Locale locale) : _locale = _knownLocale(locale);

  factory Formats.of(BuildContext context) => Formats(AppLocalizations.of(context), Localizations.localeOf(context));

  final AppLocalizations texts;
  final String _locale;

  /// A country without formats of its own takes those of its language.
  static String _knownLocale(Locale locale) {
    final full = '${locale.languageCode}_${locale.countryCode}';
    if (DateFormat.localeExists(full) && numberFormatSymbols.containsKey(full)) return full;
    // Plain English would be American, with the month before the day.
    return locale.languageCode == 'en' ? 'en_GB' : locale.languageCode;
  }

  // ---- Numbers ------------------------------------------------------------------------

  String kwh(double? value) =>
      value == null ? texts.unknown : '${number(value, value.abs() >= _wholeFrom ? 0 : 1)} kWh';

  String kw(double? value) => value == null ? texts.unknown : '${number(value, 1)} kW';

  /// A figure of the plant, as its data sheet gives it: 5,25 kW but 3 kW.
  String exactKw(double? value) => value == null ? texts.unknown : '${_exact(value)} kW';

  String exactKwh(double? value) => value == null ? texts.unknown : '${_exact(value)} kWh';

  String _exact(double value) =>
      _plainSpaces((NumberFormat.decimalPattern(_locale)..maximumFractionDigits = _exactDecimals).format(value));

  /// How much more or less, always with its sign: +4%.
  String change(double ratio) {
    final percent = (ratio * 100).round();
    final sign = switch (percent) {
      0 => '',
      > 0 => '+',
      _ => _minus,
    };
    return '$sign${wholePercent(percent.abs())}';
  }

  String percent(double? ratio) =>
      ratio == null ? texts.unknown : _plainSpaces(NumberFormat.percentPattern(_locale).format(ratio));

  String wholePercent(int? value) => percent(value == null ? null : value / 100);

  /// With a real minus sign, and none before a zero.
  String number(double value, int decimals) => '${_sign(value, decimals)}${_digits(value, decimals)}';

  String money(double value, Currency currency) =>
      '${_sign(value, currency.decimals)}${_withSymbol(_digits(value, currency.decimals), currency)}';

  /// A round amount, like a limit.
  String wholeMoney(int value, Currency currency) => _withSymbol(number(value.toDouble(), 0), currency);

  /// A price per kWh with all its decimals, but at least two.
  String price(double value) => _plainSpaces(
    (NumberFormat.decimalPattern(_locale)
          ..minimumFractionDigits = 2
          ..maximumFractionDigits = _priceDecimals)
        .format(value),
  );

  String priceIn(Currency currency, double value) => _withSymbol(price(value), currency);

  String _digits(double value, int decimals) =>
      _plainSpaces(NumberFormat.decimalPatternDigits(locale: _locale, decimalDigits: decimals).format(value.abs()));

  static String _sign(double value, int decimals) {
    final isZero = double.parse(value.abs().toStringAsFixed(decimals)) == 0;
    return value < 0 && !isZero ? _minus : '';
  }

  /// Before the amount or after it, as the language does. Letters need a space.
  String _withSymbol(String amount, Currency currency) {
    final pattern = numberFormatSymbols[_locale]?.CURRENCY_PATTERN ?? '';
    if (!pattern.startsWith('\u00A4')) return '$amount ${currency.symbol}';
    final needsSpace = pattern.startsWith('\u00A4\u00A0') || RegExp(r'\p{L}$', unicode: true).hasMatch(currency.symbol);
    return needsSpace ? '${currency.symbol} $amount' : '${currency.symbol}$amount';
  }

  static String _plainSpaces(String text) => text.replaceAll('\u00A0', ' ');

  // ---- Dates --------------------------------------------------------------------------

  String period(Period period) => switch (period.kind) {
    PeriodKind.day => DateFormat.yMMMMEEEEd(_locale).format(period.start),
    PeriodKind.week => _dayRange(period.buckets.first, period.buckets.last),
    PeriodKind.month => DateFormat.yMMMM(_locale).format(period.start),
    PeriodKind.year => '${period.start.year}',
  };

  /// Says the month and the year only once when they are the same.
  String _dayRange(DateTime first, DateTime last) {
    final day = _dayBeforeMonth;
    final start = switch ((first.year == last.year, first.month == last.month)) {
      (true, true) when day != null => day.format(first),
      (true, _) => dayMonth(first),
      (false, _) => DateFormat.yMMMMd(_locale).format(first),
    };
    return '$start – ${DateFormat.yMMMMd(_locale).format(last)}';
  }

  /// The day alone, with the dot that some languages add. Null where the month comes first.
  DateFormat? get _dayBeforeMonth {
    final pattern = DateFormat.MMMMd(_locale).pattern ?? '';
    return pattern.startsWith('d') ? DateFormat(pattern.split(' ').first, _locale) : null;
  }

  /// The full name of one step of [kind], for tables and tooltips.
  String bucket(PeriodKind kind, DateTime bucket) => switch (kind) {
    PeriodKind.day => texts.hour('${bucket.hour}'),
    PeriodKind.week => '${DateFormat.EEEE(_locale).format(bucket)} ${bucket.day}',
    PeriodKind.month => dayMonth(bucket),
    PeriodKind.year => DateFormat('LLLL', _locale).format(bucket),
  };

  /// The short name of one step, for the axis of a chart.
  String axis(PeriodKind kind, DateTime bucket) => switch (kind) {
    PeriodKind.day => '${bucket.hour}',
    PeriodKind.week => _shortWeekday(bucket),
    PeriodKind.month => '${bucket.day}',
    PeriodKind.year => DateFormat('LLLLL', _locale).format(bucket),
  };

  /// European Portuguese has no short names of its own: whole ones would overlap.
  String _shortWeekday(DateTime day) {
    final name = DateFormat.E(_locale).format(day);
    return name.length > _longestShortName ? name.substring(0, 3) : name;
  }

  /// On 24 hours everywhere, like the axis of the chart.
  String time(DateTime time) => DateFormat('HH:mm', _locale).format(time);

  String dayTime(DateTime time) => texts.dayTime(dayMonth(time), this.time(time));

  String date(DateTime? date) => date == null ? texts.unknown : DateFormat.yMMMMd(_locale).format(date);

  String dayMonth(DateTime date) => DateFormat.MMMMd(_locale).format(date);
}

/// Reads a number typed with a comma or a dot, whatever the language.
double? parseDecimal(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || !value.isFinite) return null;
  // '-0' would be written back with its sign.
  return value == 0 ? 0 : value;
}
