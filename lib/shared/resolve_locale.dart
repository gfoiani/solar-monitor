import 'dart:ui';

import '../core/data/app_language.dart';

/// The language to show, with the country that decides how dates and numbers are written.
/// [phone] are the languages of the phone, the preferred first. Without a translation for
/// any of them the app speaks English.
Locale resolveLocale(List<Locale> phone, {AppLanguage? chosen}) {
  for (final Locale(:languageCode, :countryCode) in phone) {
    final language = AppLanguage.ofCode(languageCode);
    if (language == null || (chosen != null && language != chosen)) continue;
    return Locale(language.code, countryCode ?? language.defaultRegion);
  }
  final language = chosen ?? AppLanguage.english;
  return Locale(language.code, language.defaultRegion);
}
