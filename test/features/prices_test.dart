import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/prices.dart';

import '../fixtures.dart';
import 'helpers.dart';

const _old = EnergyPrices(buy: 0.20, sell: 0.05);

AppSettings _with(PriceList prices) =>
    AppSettings(solarEdge: bothAccounts.solarEdge, foxEss: bothAccounts.foxEss, prices: prices);

/// Every step makes 2 kWh and sells 1: the house uses 1.
PeriodReading _reading(Period period) => PeriodReading(
  solar: SourceReading(
    savedAt: testNow,
    value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 5)],
  ),
  fox: SourceReading(
    savedAt: testNow,
    value: foxReport(length: period.length, gridExport: 1),
  ),
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _openPrices(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Impostazioni'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Prezzi dell\'energia'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new price starts this month and leaves the earlier ones alone', (tester) async {
    final store = await pumpApp(
      tester,
      settings: _with(PriceList.single(_old)),
      repository: FakePlantRepository(onPeriod: _reading),
    );
    await _openPrices(tester);
    expect(find.text('Per tutti i dati'), findsOneWidget);

    await _tap(tester, find.text('Aggiungi un nuovo prezzo'));
    expect(find.text('luglio 2026'), findsOneWidget);
    await tester.enterText(_field('Quanto paghi'), '0,30');
    await tester.enterText(_field('Quanto ti pagano'), '0,10');
    await _tap(tester, find.text('Salva'));

    expect(find.text('Da luglio 2026'), findsOneWidget);
    expect(find.text('Fino a giugno 2026'), findsOneWidget);
    final saved = (await SettingsStore(store).load())?.prices;
    expect(saved?.at(DateTime(2026, 6, 30)).buy, 0.20);
    expect(saved?.at(DateTime(2026, 7)).buy, 0.30);

    await _tap(tester, find.byTooltip('Indietro'));
    await _tap(tester, find.byTooltip('Indietro'));
    await _tap(tester, find.text('Risparmio'));
    // 15 days of July at the new price, then 30 of June at the old one. Each day uses 4 kWh,
    // 1.2 of them in the inverter, and sells one.
    expect(find.text('14,23 €'), findsOneWidget);
    await _tap(tester, find.byTooltip('Precedente'));
    expect(find.text('18,30 €'), findsOneWidget);
  });

  testWidgets('says where to read each price', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
      textScale: 2,
      size: const Size(340, 640),
    );
    await _openPrices(tester);
    await _tap(tester, find.text('Imposta i prezzi'));
    expect(find.textContaining('Scontrino dell\'energia'), findsNothing);

    for (final (question, answer) in [
      ('Dove lo trovo in bolletta?', 'Scontrino dell\'energia'),
      ('Come lo calcolo?', 'Area Clienti'),
    ]) {
      await tester.ensureVisible(find.text(question));
      await tester.pumpAndSettle();
      await _tap(tester, find.text(question));
      expect(find.textContaining(answer), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a price can start in another month', (tester) async {
    final store = await pumpApp(tester, settings: _with(PriceList.single(_old)));
    await _openPrices(tester);
    await _tap(tester, find.text('Aggiungi un nuovo prezzo'));

    await _tap(tester, find.byTooltip('Mese precedente'));
    await _tap(tester, find.byTooltip('Mese precedente'));
    await tester.enterText(_field('Quanto paghi'), '0,30');
    await tester.enterText(_field('Quanto ti pagano'), '0,10');
    await _tap(tester, find.text('Salva'));

    expect((await SettingsStore(store).load())?.prices?.entries.last.from, DateTime(2026, 5));
  });

  testWidgets('warns before replacing the price of the same month', (tester) async {
    await pumpApp(
      tester,
      settings: _with(PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 7), prices: _old))),
    );
    await _openPrices(tester);
    await _tap(tester, find.text('Aggiungi un nuovo prezzo'));

    expect(find.textContaining('Sostituisce'), findsOneWidget);
    await _tap(tester, find.byTooltip('Mese precedente'));
    expect(find.textContaining('Sostituisce'), findsNothing);
  });

  testWidgets('a price can be corrected without losing its decimals', (tester) async {
    final store = await pumpApp(
      tester,
      settings: _with(PriceList.single(const EnergyPrices(buy: 0.256789, sell: 0.1))),
    );
    await _openPrices(tester);
    await _tap(tester, find.text('Per tutti i dati'));
    await _tap(tester, find.text('Salva'));

    expect((await SettingsStore(store).load())?.prices?.entries.single.prices.buy, 0.256789);
  });

  testWidgets('a price can be removed, after asking', (tester) async {
    final store = await pumpApp(
      tester,
      settings: _with(
        PriceList.single(_old)
            .withEntry(PriceEntry(from: DateTime(2026, 7), prices: const EnergyPrices(buy: 0.3, sell: 0.1))),
      ),
    );
    await _openPrices(tester);

    await _tap(tester, find.byTooltip('Elimina').first);
    await _tap(tester, find.text('Elimina'));

    expect((await SettingsStore(store).load())?.prices?.entries.single.prices.buy, 0.20);
    expect(find.text('Per tutti i dati'), findsOneWidget);
  });

  testWidgets('the list and its form fit a small phone with very large text', (tester) async {
    await pumpApp(
      tester,
      settings: _with(PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 7), prices: _old))),
      textScale: 2,
      size: const Size(340, 640),
    );
    await _openPrices(tester);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Aggiungi un nuovo prezzo'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Aggiungi un nuovo prezzo'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('correcting a price warns that past months change too', (tester) async {
    await pumpApp(
      tester,
      settings: _with(PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 7), prices: _old))),
    );
    await _openPrices(tester);

    await _tap(tester, find.text('Fino a giugno 2026'));
    expect(find.text('Correggi il prezzo'), findsOneWidget);
    expect(find.textContaining('Cambia anche'), findsOneWidget);
    await _tap(tester, find.text('Annulla'));

    // This one starts in the current month: it has no past to change.
    await _tap(tester, find.text('Da luglio 2026'));
    expect(find.text('Correggi il prezzo'), findsOneWidget);
    expect(find.textContaining('Cambia anche'), findsNothing);
  });

  testWidgets('moving a price later says what happens to the months it leaves', (tester) async {
    await pumpApp(
      tester,
      settings: _with(PriceList.single(_old).withEntry(PriceEntry(from: DateTime(2026, 5), prices: _old))),
    );
    await _openPrices(tester);
    await _tap(tester, find.text('Da maggio 2026'));
    expect(find.textContaining('tornano al prezzo precedente'), findsNothing);

    await _tap(tester, find.byTooltip('Mese successivo'));
    expect(find.textContaining('tornano al prezzo precedente'), findsOneWidget);
  });

  testWidgets('the last button stays above the navigation bar of the phone', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 144);
    addTearDown(tester.view.resetPadding);
    final months = [for (var m = 1; m <= 7; m++) PriceEntry(from: DateTime(2026, m), prices: _old)];
    await pumpApp(tester, settings: _with(PriceList.of(months)!), size: const Size(340, 500));
    await _openPrices(tester);

    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pumpAndSettle();

    final bar = tester.view.padding.bottom / tester.view.devicePixelRatio;
    final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final button = tester.getRect(find.text('Aggiungi un nuovo prezzo'));
    expect(button.bottom, lessThan(height - bar));
  });
}
