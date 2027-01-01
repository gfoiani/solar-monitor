import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/data/app_language.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/currency.dart';
import 'package:solar_monitor/l10n/app_localizations.dart';
import 'package:solar_monitor/shared/failure_texts.dart';

import 'formats.dart';

Map<String, String> _messages(String code) {
  final json = jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (!key.startsWith('@')) key: value as String,
  };
}

/// The values that each message takes, as the Italian file declares them.
Map<String, Set<String>> _placeholders() {
  final json = jsonDecode(File('lib/l10n/app_it.arb').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (value case {'placeholders': final Map<String, dynamic> names} when key.startsWith('@'))
        key.substring(1): names.keys.toSet(),
  };
}

void main() {
  final italian = _messages('it');
  final others = [
    for (final language in AppLanguage.values)
      if (language != AppLanguage.italian) language.code,
  ];

  test('the languages to choose from are those with a translation', () {
    expect(AppLanguage.values.map((l) => l.code).toSet(), {
      for (final locale in AppLocalizations.supportedLocales) locale.languageCode,
    });
  });

  for (final code in others) {
    final messages = _messages(code);

    test('no text is missing, left over or empty: $code', () {
      expect(messages.keys.toSet(), italian.keys.toSet());
      expect(messages.entries.where((e) => e.value.trim().isEmpty), isEmpty);
    });

    test('every value reaches the translated text: $code', () {
      for (final MapEntry(:key, value: names) in _placeholders().entries) {
        // Only the Italian texts tell one currency from another.
        for (final name in names.difference({'currency'})) {
          expect(messages[key], matches(RegExp('\\{$name[,}]')), reason: '$key, $name');
        }
      }
    });

    test('no sentence was left in Italian: $code', () {
      final same = [
        for (final MapEntry(:key, :value) in italian.entries)
          if (value.split(' ').length > 3 && messages[key] == value) key,
      ];
      expect(same, isEmpty);
    });
  }

  for (final language in AppLanguage.values) {
    final texts = formatsIn(language.code).texts;

    test('every failure is explained: ${language.code}', () {
      final sentences = {
        for (final failure in ApiFailure.values)
          describeApiFailure(ResponseApiException(ApiService.foxEss, failure, code: 503), texts),
      };
      expect(sentences, hasLength(ApiFailure.values.length));
      expect(sentences, everyElement(startsWith('FoxESS')));
      expect(
        describeApiFailure(const ResponseApiException(ApiService.foxEss, ApiFailure.httpStatus, code: 503), texts),
        contains('503'),
      );
      expect(
        describeStorageFailure(const StorageException(), texts),
        isNot(describeStorageFailure(const StorageException.beyondRepair(), texts)),
      );
    });

    test('every currency has a name: ${language.code}', () {
      final names = {for (final currency in Currency.values) texts.currencyName(currency.code)};
      expect(names, hasLength(Currency.values.length));
    });
  }

  test('the steps of a guide are never empty', () {
    for (final language in AppLanguage.values) {
      final texts = lookupAppLocalizations(Locale(language.code));
      for (final guide in [
        texts.solarEdgeSteps,
        texts.foxEssSteps,
        for (final currency in [Currency.eur, Currency.usd]) ...[
          texts.buySteps(currency.code),
          texts.sellSteps(currency.code),
        ],
      ]) {
        final steps = guide.split('\n\n');
        expect(steps.length, greaterThan(2), reason: '${language.code}: $guide');
        expect(steps.every((step) => step.trim().isNotEmpty), isTrue, reason: '${language.code}: $guide');
      }
    }
  });

  test('French punctuation never starts a line on its own', () {
    final breakable = RegExp('« | [?!:;»]');
    expect([
      for (final MapEntry(:key, :value) in _messages('fr').entries)
        if (breakable.hasMatch(value)) key,
    ], isEmpty);
  });

  test('French months that start with a vowel need no elision', () {
    final texts = lookupAppLocalizations(const Locale('fr'));
    for (final text in [texts.pricesFrom('avril 2027'), texts.pricesBetween('avril 2027', 'août 2027')]) {
      expect(text, isNot(matches(RegExp(r'\b[Dd]e a'))));
    }
    expect(texts.validFrom, isNot(endsWith(' de')));
  });

  test('says so when a service gives an error without a code', () {
    const error = ResponseApiException(ApiService.foxEss, ApiFailure.errorCode);
    expect(describeApiFailure(error, formatsIn('it').texts), 'FoxESS: errore del servizio (codice assente).');
  });
}
