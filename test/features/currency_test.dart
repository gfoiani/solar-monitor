import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/currency.dart';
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

AppSettings _with({PriceList? prices, Currency currency = Currency.eur}) => AppSettings(
  solarEdge: bothAccounts.solarEdge,
  foxEss: bothAccounts.foxEss,
  prices: prices,
  currency: currency,
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String currency) async {
  await _tap(tester, find.byTooltip('Impostazioni'));
  await _tap(tester, find.text('Valuta'));
  await tester.scrollUntilVisible(find.textContaining(currency), 200, scrollable: find.byType(Scrollable).last);
  await _tap(tester, find.textContaining(currency));
  await tester.pageBack();
  await tester.pumpAndSettle();
}

void main() {
  final repository = FakePlantRepository(onPeriod: _reading);
  final prices = PriceList.single(const EnergyPrices(buy: 0.20, sell: 0.05));

  testWidgets('a chosen currency is shown everywhere and converts nothing', (tester) async {
    final store = await pumpApp(tester, settings: _with(prices: prices), repository: repository);
    await _choose(tester, 'Franco svizzero');

    expect(find.textContaining('0,20 CHF'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Risparmio'));
    // 15 days that use 1 kWh and sell 1.
    expect(find.text('3,75 CHF'), findsWidgets);
    expect(find.textContaining('€'), findsNothing);

    final saved = await SettingsStore(store).load();
    expect(saved?.currency, Currency.chf);
    expect(saved?.prices?.entries.single.prices.buy, 0.20);
  });

  testWidgets('warns that the prices already typed are not converted', (tester) async {
    await pumpApp(tester, settings: _with(prices: prices), repository: repository);
    await _tap(tester, find.byTooltip('Impostazioni'));
    await _tap(tester, find.text('Valuta'));

    expect(find.textContaining('non vengono convertiti'), findsOneWidget);
  });

  testWidgets('the price form asks in the chosen currency, with limits that suit it', (tester) async {
    final store = await pumpApp(
      tester,
      settings: _with(currency: Currency.huf),
      repository: repository,
    );
    await _tap(tester, find.text('Risparmio'));
    await _tap(tester, find.text('Imposta i prezzi'));
    expect(find.text('Ft/kWh', skipOffstage: false), findsWidgets);

    await tester.enterText(_field('Quanto paghi'), '900');
    await tester.enterText(_field('Quanto ti pagano'), '5');
    await _tap(tester, find.text('Salva'));
    expect(find.textContaining('500 Ft'), findsOneWidget);

    await tester.enterText(_field('Quanto paghi'), '38,5');
    await _tap(tester, find.text('Salva'));
    expect((await SettingsStore(store).load())?.prices?.entries.single.prices.buy, 38.5);
  });

  testWidgets('the steps of the Italian bill are only for euros', (tester) async {
    await pumpApp(
      tester,
      settings: _with(currency: Currency.chf),
      repository: repository,
    );
    await _tap(tester, find.text('Risparmio'));
    await _tap(tester, find.text('Imposta i prezzi'));
    await _tap(tester, find.byIcon(Icons.help_outline).first);

    expect(find.textContaining('Scontrino dell\'energia'), findsNothing);
    expect(find.textContaining('quote fisse'), findsOneWidget);
  });

  test('changing prices or accounts keeps the currency', () {
    final settings = _with(prices: prices, currency: Currency.gbp);

    expect(settings.withPrices(null).currency, Currency.gbp);
    expect(settings.withAccounts(solarEdge: settings.solarEdge, foxEss: null).currency, Currency.gbp);
    expect(settings.withCurrency(Currency.pln).prices, same(prices));
  });
}
