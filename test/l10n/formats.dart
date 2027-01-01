import 'dart:ui';

import 'package:intl/date_symbol_data_local.dart';
import 'package:solar_monitor/l10n/app_localizations.dart';
import 'package:solar_monitor/shared/format.dart';

/// Texts and formats without a screen. In the app Flutter loads the names of the months.
Formats formatsIn(String language, [String? region]) {
  initializeDateFormatting();
  final locale = Locale(language, region);
  return Formats(lookupAppLocalizations(locale), locale);
}
