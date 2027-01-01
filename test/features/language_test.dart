import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/app_language.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/prices.dart';

import '../fixtures.dart';
import 'helpers.dart';

PeriodReading _reading(Period period) => PeriodReading(
  solar: SourceReading(
    savedAt: testNow,
    value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 2)],
  ),
  fox: SourceReading(
    savedAt: testNow,
    value: foxReport(length: period.length, gridExport: 1),
  ),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openLanguages(WidgetTester tester) async {
  await _tap(tester, find.byIcon(Icons.settings_outlined));
  await _tap(tester, find.byIcon(Icons.language));
}

class _UnreadableStore extends InMemoryKeyValueStore {
  @override
  Future<String?> read(String key) => throw const StorageException();
}

void main() {
  final repository = FakePlantRepository(onPeriod: _reading);

  testWidgets('speaks the language of the phone', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: repository,
      phoneLocales: const [Locale('de', 'DE')],
    );

    expect(find.text('Heute'), findsOneWidget);
    expect(find.text('Oggi'), findsNothing);
  });

  testWidgets('speaks English on a phone in a language it does not know', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: repository,
      phoneLocales: const [Locale('nl', 'NL')],
    );

    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('a language chosen in the settings changes the app at once and is remembered', (tester) async {
    final preferences = InMemoryKeyValueStore();
    await pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: preferences);
    await _openLanguages(tester);
    for (final language in AppLanguage.values) {
      expect(find.text(language.nativeName), findsOneWidget);
    }

    await _tap(tester, find.text('English'));
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Lingua'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: preferences);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('can go back to the language of the phone', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository);
    await _openLanguages(tester);
    await _tap(tester, find.text('English'));

    await _tap(tester, find.text('Phone language'));

    expect(find.text('Lingua'), findsOneWidget);
  });

  testWidgets('follows the phone when its language changes', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository);

    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    await tester.pumpAndSettle();

    expect(find.text('Oggi'), findsNothing);
    expect(find.text('Aujourd\'hui'), findsOneWidget);
  });

  testWidgets('can be chosen before connecting anything', (tester) async {
    await pumpApp(tester);
    await _tap(tester, find.byIcon(Icons.language));
    await _tap(tester, find.text('English'));
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Connect your system'), findsOneWidget);
  });

  testWidgets('erasing everything keeps the language', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository);
    await _openLanguages(tester);
    await _tap(tester, find.text('English'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Delete all data'));
    await _tap(tester, find.text('Delete'));

    expect(find.text('Connect your system'), findsOneWidget);
  });

  testWidgets('says so when the choice cannot be saved', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: repository,
      preferenceStore: FailingStore()..failsToWrite = true,
    );
    await _openLanguages(tester);
    await _tap(tester, find.text('English'));

    expect(find.text('Lingua'), findsOneWidget);
    expect(find.textContaining('Riavvialo e riprova.'), findsOneWidget);
  });

  testWidgets('a choice that cannot be read does not stop the app', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: _UnreadableStore());

    expect(find.text('Oggi'), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    final locales = [Locale(language.code)];
    const small = Size(340, 640);

    testWidgets('every screen fits a small phone with very large text: ${language.code}', (tester) async {
      await pumpApp(
        tester,
        settings: AppSettings(
          solarEdge: bothAccounts.solarEdge,
          foxEss: bothAccounts.foxEss,
          prices: PriceList.single(const EnergyPrices(buy: 0.2, sell: 0.1)),
        ),
        repository: repository,
        phoneLocales: locales,
        textScale: 2,
        size: small,
      );
      for (final tab in [Icons.bar_chart, Icons.savings_outlined]) {
        await tester.tap(find.byIcon(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$tab');
      }
      for (final page in [Icons.link, Icons.payments_outlined, Icons.language, Icons.currency_exchange]) {
        await _tap(tester, find.byIcon(Icons.settings_outlined));
        await _tap(tester, find.byIcon(page));
        expect(tester.takeException(), isNull, reason: '$page');
        if (page == Icons.payments_outlined) {
          await _tap(tester, find.byIcon(Icons.add));
          expect(tester.takeException(), isNull, reason: 'price form');
          for (var i = 0; i < 2; i++) {
            await _tap(tester, find.byIcon(Icons.help_outline).at(i));
            expect(tester.takeException(), isNull, reason: 'price steps');
          }
          await _tap(tester, find.byType(TextButton).last);
        }
        for (var i = 0; i < 2; i++) {
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('the first screen fits a small phone with very large text: ${language.code}', (tester) async {
      await pumpApp(tester, phoneLocales: locales, textScale: 2, size: small);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 2; i++) {
        await _tap(tester, find.byIcon(Icons.help_outline).at(i));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
