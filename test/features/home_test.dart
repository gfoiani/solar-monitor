import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/savings.dart';

import '../fixtures.dart';
import 'helpers.dart';

/// Each bucket makes 1 kWh, sells 0.2, stores 0.3, and takes 0.25 each from battery and grid.
PeriodReading _reading(Period period) => PeriodReading(
      solar: SourceReading(
        savedAt: testNow,
        value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 1)],
      ),
      fox: SourceReading(
        savedAt: testNow,
        value: foxReport(
          length: period.length,
          gridImport: 0.25,
          gridExport: 0.2,
          charge: 0.3,
          discharge: 0.25,
        ),
      ),
    );

void main() {
  testWidgets('today shows what was made, what was used and the two shares', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: FakePlantRepository(onPeriod: _reading));

    // 16 hours have started: 1 kWh made and 1 kWh used in each.
    expect(find.text('16,0 kWh'), findsWidgets);
    expect(find.text('75%'), findsOneWidget, reason: 'share of use that did not come from the grid');
    expect(find.text('80%'), findsOneWidget, reason: 'share of production that stayed home');
    expect(find.text('Venduta alla rete'), findsOneWidget);
  });

  testWidgets('today explains what is happening now', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: _reading,
        liveReading: const LiveReading(
          solar: SourceReading(value: 2),
          fox: SourceReading(
            value: FoxLive(
              gridImport: 0,
              gridExport: 0,
              batteryCharge: 1.2,
              batteryDischarge: 0,
              batteryLevel: 64,
            ),
          ),
        ),
      ),
    );

    expect(find.text('2,0 kW'), findsOneWidget);
    expect(find.text('0,8 kW'), findsOneWidget, reason: 'home: 2 made, 1.2 into the battery');
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('Il sole copre la casa e carica la batteria.'), findsOneWidget);
  });

  testWidgets('a failing service is named and its old data is dated', (tester) async {
    final repository = FakePlantRepository(
      onPeriod: (period) => PeriodReading(
        solar: SourceReading(
          value: _reading(period).solar.value,
          savedAt: DateTime(2026, 7, 15, 9, 5),
          error: const NetworkApiException(ApiService.solarEdge),
        ),
        fox: const SourceReading(error: AuthApiException(ApiService.foxEss, 'chiave API non valida o scaduta.')),
      ),
    );

    await pumpApp(tester, settings: bothAccounts, repository: repository);

    expect(find.textContaining('SolarEdge: servizio non raggiungibile.'), findsOneWidget);
    expect(find.textContaining('salvati il 15 luglio alle 09:05'), findsOneWidget);
    expect(find.textContaining('FoxESS: chiave API non valida'), findsOneWidget);
  });

  testWidgets('unknown values read n.d., never zero', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (_) => const PeriodReading(
          solar: SourceReading(error: NetworkApiException(ApiService.solarEdge)),
          fox: SourceReading(error: NetworkApiException(ApiService.foxEss)),
        ),
      ),
    );

    expect(find.text('n.d.'), findsWidgets);
    expect(find.textContaining(RegExp(r'^0(,0)? ?k')), findsNothing);
  });

  testWidgets('with SolarEdge alone it shows production and says what is missing', (tester) async {
    await pumpApp(
      tester,
      settings: AppSettings(solarEdge: bothAccounts.solarEdge),
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(solar: _reading(p).solar, fox: const SourceReading()),
      ),
    );

    expect(find.text('16,0 kWh'), findsWidgets);
    expect(find.textContaining('FoxESS non è collegato'), findsOneWidget);
  });

  testWidgets('says when hours are missing from the totals', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: _reading(p).solar,
          fox: SourceReading(value: foxReport(length: p.length, unknown: {3, 4}), savedAt: testNow),
        ),
      ),
    );

    expect(find.textContaining('Mancano 2 ore'), findsOneWidget);
  });

  testWidgets('history moves back by day, month and year, but not into the future', (tester) async {
    final repository = FakePlantRepository(onPeriod: _reading);
    await pumpApp(tester, settings: bothAccounts, repository: repository);

    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();
    expect(find.text('martedì 14 luglio 2026'), findsOneWidget, reason: 'opens on yesterday');

    await tester.tap(find.text('Mese'));
    await tester.pumpAndSettle();
    expect(find.text('luglio 2026'), findsOneWidget);
    final next = find.byTooltip('Successivo');
    expect(tester.widget<IconButton>(find.ancestor(of: next, matching: find.byType(IconButton)).first).onPressed, isNull);

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    expect(find.text('giugno 2026'), findsOneWidget);
    expect(repository.asked, contains(Period.month(DateTime(2026, 6))));
  });

  testWidgets('savings ask for the prices first, then show euros', (tester) async {
    final store = await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
    );
    await tester.tap(find.text('Risparmio'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Imposta i prezzi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto paghi'), '0,32');
    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto ti pagano'), '0,10');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    // July so far: 15 days, 1 kWh used each. Saved: 15 × (0.32 − 0.25 × 0.32 + 0.2 × 0.10).
    expect(find.text('3,90 €'), findsOneWidget);
    expect(store.keys, isNotEmpty);
  });

  testWidgets('prices must make sense', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: FakePlantRepository(onPeriod: _reading));
    await tester.tap(find.text('Risparmio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Imposta i prezzi'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto paghi'), '30');
    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto ti pagano'), 'abc');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    expect(find.textContaining('tra 0 e 2'), findsNWidgets(2));
  });

  testWidgets('every screen fits a small phone with very large text', (tester) async {
    await pumpApp(
      tester,
      settings: AppSettings(
        solarEdge: bothAccounts.solarEdge,
        foxEss: bothAccounts.foxEss,
        prices: const EnergyPrices(buy: 0.3, sell: 0.1),
      ),
      repository: FakePlantRepository(onPeriod: _reading),
      textScale: 2,
      size: const Size(340, 640),
    );

    for (final tab in ['Storico', 'Risparmio', 'Oggi']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('the live card names a failing service', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: _reading,
        liveReading: LiveReading(
          solar: SourceReading(value: 2, savedAt: testNow),
          fox: const SourceReading(error: RateLimitApiException(ApiService.foxEss)),
        ),
      ),
    );

    expect(find.text('2,0 kW'), findsOneWidget);
    expect(find.textContaining('FoxESS: troppe richieste'), findsOneWidget);
    expect(find.textContaining('alle 15:20'), findsOneWidget);
  });

  testWidgets('old live values are not shown as current', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: _reading,
        liveReading: LiveReading(
          solar: SourceReading(value: 2, savedAt: testNow),
          fox: SourceReading(value: const FoxLive(batteryLevel: 64), savedAt: DateTime(2026, 7, 15, 9, 10)),
        ),
      ),
    );

    expect(find.text('64%'), findsNothing);
    expect(find.textContaining('FoxESS: dati fermi al 15 luglio alle 09:10'), findsOneWidget);
  });

  testWidgets('coming back to the app reads the live values again', (tester) async {
    final repository = FakePlantRepository(
      onPeriod: _reading,
      liveReading: const LiveReading(solar: SourceReading(value: 2), fox: SourceReading()),
    );
    await pumpApp(tester, settings: bothAccounts, repository: repository);

    repository.liveReading = const LiveReading(solar: SourceReading(value: 3), fox: SourceReading());
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('3,0 kW'), findsOneWidget);
  });

  testWidgets('table numbers say what they are to a screen reader', (tester) async {
    await pumpApp(tester, settings: bothAccounts, repository: FakePlantRepository(onPeriod: _reading));

    await tester.tap(find.text('Vedi i numeri'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Prodotta 1,0 kWh'), findsNWidgets(16));
  });
}
