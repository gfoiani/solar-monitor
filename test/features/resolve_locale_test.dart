import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/data/app_language.dart';
import 'package:solar_monitor/shared/resolve_locale.dart';

void main() {
  test('follows the phone, country included', () {
    expect(resolveLocale(const [Locale('de', 'CH')]), const Locale('de', 'CH'));
  });

  test('takes the first language of the phone that the app speaks', () {
    expect(resolveLocale(const [Locale('nl', 'NL'), Locale('fr', 'BE')]), const Locale('fr', 'BE'));
  });

  test('falls back to English', () {
    expect(resolveLocale(const [Locale('nl', 'NL')]), const Locale('en', 'GB'));
    expect(resolveLocale(const []), const Locale('en', 'GB'));
  });

  test('a chosen language wins, with the country of the phone when it speaks it', () {
    const phone = [Locale('it', 'IT'), Locale('de', 'AT')];
    expect(resolveLocale(phone, chosen: AppLanguage.german), const Locale('de', 'AT'));
    expect(resolveLocale(phone, chosen: AppLanguage.french), const Locale('fr', 'FR'));
  });

  test('ignores the script, which no supported language needs', () {
    const phone = [Locale.fromSubtags(languageCode: 'de', scriptCode: 'Latn', countryCode: 'DE')];
    expect(resolveLocale(phone), const Locale('de', 'DE'));
  });
}
