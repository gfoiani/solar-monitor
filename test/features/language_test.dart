import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/features/history/years_card.dart';
import 'package:solar_monitor/core/energy/production_history.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_plant.dart';
import 'package:solar_monitor/core/api/fox_ess/battery_plant.dart';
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

Future<void> _openLanguages(WidgetTester tester) async {
  await scrollAndTap(tester, find.byIcon(Icons.settings_outlined));
  await scrollAndTap(tester, find.byIcon(Icons.language));
}

class _UnreadableStore extends InMemoryKeyValueStore {
  @override
  Future<String?> read(String key) => throw const StorageException();
}

void main() {
  final repository = FakePlantRepository(onPeriod: _reading);

  // The longest sentences of the plant and of the comparisons.
  final troubledPlant = FakePlantRepository(
    onPeriod: _reading,
    plantDetails: PlantDetails(
      solar: SourceReading(
        savedAt: testNow,
        value: const SolarPlant(
          peakPowerKw: 5.25,
          panelCount: 4,
          panelModel: 'Mono 400 W (Half Cut 4 Full Black)',
          alertCount: 12,
        ),
      ),
      battery: SourceReading(
        savedAt: testNow,
        value: const BatteryPlant(status: FoxStatus.fault),
      ),
    ),
    onPanels: (_) => SourceReading(
      savedAt: testNow,
      value: [
        for (final (i, kwh) in [1000.0, 1000.0, 1000.0, 500.0].indexed) PanelEnergy(name: '1.0.${i + 1}', kwh: kwh),
      ],
    ),
    history: SourceReading(
      savedAt: testNow,
      value: ProductionHistory(
        since: DateTime(2024, 9, 25),
        months: {
          for (final year in [2024, 2025, 2026])
            for (var month = 1; month <= 12; month++) DateTime(year, month): 1000,
        },
      ),
    ),
  );

  testWidgets('speaks the language of the phone', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository, phoneLocales: const [Locale('de', 'DE')]);

    expect(find.text('Heute'), findsOneWidget);
    expect(find.text('Oggi'), findsNothing);
  });

  testWidgets('speaks English on a phone in a language it does not know', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository, phoneLocales: const [Locale('nl', 'NL')]);

    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('a language chosen in the settings changes the app at once and is remembered', (tester) async {
    final preferences = InMemoryKeyValueStore();
    await pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: preferences);
    await _openLanguages(tester);
    for (final language in AppLanguage.values) {
      expect(find.text(language.nativeName), findsOneWidget);
    }

    await scrollAndTap(tester, find.text('English'));
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Lingua'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: preferences);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('can go back to the language of the phone', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository);
    await _openLanguages(tester);
    await scrollAndTap(tester, find.text('English'));

    await scrollAndTap(tester, find.text('Phone language'));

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
    await scrollAndTap(tester, find.byIcon(Icons.language));
    await scrollAndTap(tester, find.text('English'));
    await goBack(tester);

    expect(find.text('Connect your system'), findsOneWidget);
  });

  testWidgets('erasing everything keeps the language', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository);
    await _openLanguages(tester);
    await scrollAndTap(tester, find.text('English'));
    await goBack(tester);
    await scrollAndTap(tester, find.text('Delete all data'));
    await scrollAndTap(tester, find.text('Delete'));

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
    await scrollAndTap(tester, find.text('English'));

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
        repository: troubledPlant,
        phoneLocales: locales,
        textScale: 2,
        size: small,
      );
      for (final tab in [Icons.bar_chart, Icons.savings_outlined, Icons.solar_power_outlined]) {
        await tester.tap(find.byIcon(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$tab');
        if (tab != Icons.bar_chart) continue;
        // The last of day, week, month and year.
        final kinds = find.descendant(of: find.byType(SegmentedButton<PeriodKind>), matching: find.byType(TextButton));
        for (final index in [2, 3]) {
          await scrollAndTap(tester, kinds.at(index));
          expect(find.byType(YearsCard), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'kind $index');
        }
      }
      for (final page in [
        Icons.link,
        Icons.payments_outlined,
        Icons.language,
        Icons.currency_exchange,
        Icons.brightness_6_outlined,
      ]) {
        await scrollAndTap(tester, find.byIcon(Icons.settings_outlined));
        await scrollAndTap(tester, find.byIcon(page));
        expect(tester.takeException(), isNull, reason: '$page');
        if (page == Icons.payments_outlined) {
          await scrollAndTap(tester, find.byIcon(Icons.add));
          expect(tester.takeException(), isNull, reason: 'price form');
          for (var i = 0; i < 2; i++) {
            await scrollAndTap(tester, find.byIcon(Icons.help_outline).at(i));
            expect(tester.takeException(), isNull, reason: 'price steps');
          }
          await scrollAndTap(tester, find.byType(TextButton).last);
        }
        for (var i = 0; i < 2; i++) {
          await goBack(tester);
        }
      }
    });

    testWidgets('the first screen fits a small phone with very large text: ${language.code}', (tester) async {
      await pumpApp(tester, phoneLocales: locales, textScale: 2, size: small);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 2; i++) {
        await scrollAndTap(tester, find.byIcon(Icons.help_outline).at(i));
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('messages already on the first screen change language too', (tester) async {
    await pumpApp(tester);
    await scrollAndTap(tester, find.text('Verifica e salva'));
    expect(find.text('Compila almeno uno dei due servizi.'), findsOneWidget);
    await scrollAndTap(tester, find.byIcon(Icons.language));
    await scrollAndTap(tester, find.text('English'));
    await goBack(tester);
    expect(find.text('Fill in at least one of the two services.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'me@example.com');
    await scrollAndTap(tester, find.text('Check and save'));
    expect(find.text('Required'), findsNWidgets(2));
    await scrollAndTap(tester, find.byIcon(Icons.language));
    await scrollAndTap(tester, find.text('Deutsch'));
    await goBack(tester);
    expect(find.text('Required'), findsNothing);
    expect(find.text('Pflichtfeld'), findsNWidgets(2));
    expect(find.text('me@example.com'), findsOneWidget);
  });

  testWidgets('a chosen language follows the country of the phone when it changes', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository, phoneLocales: const [Locale('en', 'US')]);
    await _openLanguages(tester);
    await scrollAndTap(tester, find.text('English'));
    BuildContext context() => tester.element(find.byType(Scaffold).last);
    expect(Localizations.localeOf(context()), const Locale('en', 'US'));

    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    await tester.pumpAndSettle();

    expect(Localizations.localeOf(context()), const Locale('en', 'GB'));
  });
}
