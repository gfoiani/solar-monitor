import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/prices.dart';
import 'package:solar_monitor/core/energy/energy_slot.dart';
import 'package:solar_monitor/shared/energy_chart.dart';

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
    value: foxReport(length: period.length, gridImport: 0.25, gridExport: 0.2, charge: 0.3, discharge: 0.25),
  ),
);

void main() {
  testWidgets('today shows what was made, what was used and the two shares', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
    );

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
            value: FoxLive(gridImport: 0, gridExport: 0, batteryCharge: 1.2, batteryDischarge: 0, batteryLevel: 64),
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
        fox: const SourceReading(error: AuthApiException(ApiService.foxEss, ApiFailure.invalidKey)),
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
          fox: SourceReading(
            value: foxReport(length: p.length, unknown: {3, 4}),
            savedAt: testNow,
          ),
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
    expect(
      tester.widget<IconButton>(find.ancestor(of: next, matching: find.byType(IconButton)).first).onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    expect(find.text('giugno 2026'), findsOneWidget);
    expect(repository.asked, contains(Period.month(DateTime(2026, 6))));
  });

  testWidgets('savings ask for the prices first, then show euros', (tester) async {
    final store = await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (period) => PeriodReading(
          solar: SourceReading(
            savedAt: testNow,
            value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 5)],
          ),
          fox: SourceReading(
            savedAt: testNow,
            value: foxReport(length: period.length, gridImport: 2, gridExport: 1),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Risparmio'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Imposta i prezzi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto paghi'), '0,32');
    await tester.enterText(find.widgetWithText(TextFormField, 'Quanto ti pagano'), '0,10');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    // July so far: 15 days, each with 4 kWh less to buy and 1 sold, without the 17.57 of the inverter.
    expect(find.text('15,08 €'), findsOneWidget);
    expect(find.textContaining('circa 1,2 kWh al giorno'), findsOneWidget);
    expect(store.keys, isNotEmpty);
  });

  testWidgets('the inverter of a saved copy stops at the moment it was read', (tester) async {
    Future<void> showSavings(DateTime readAt) async {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        settings: AppSettings(
          solarEdge: bothAccounts.solarEdge,
          foxEss: bothAccounts.foxEss,
          prices: PriceList.single(const EnergyPrices(buy: 0.5, sell: 0)),
        ),
        repository: FakePlantRepository(
          onPeriod: (period) => PeriodReading(
            solar: SourceReading(
              savedAt: readAt,
              value: [SiteEnergyReading(start: period.start, production: 10)],
            ),
            fox: SourceReading(
              savedAt: readAt,
              value: foxReport(
                length: period.length,
                unknown: {for (var i = 1; i < period.length; i++) i},
                gridImport: 1,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Risparmio'));
      await tester.pumpAndSettle();
    }

    // 10 kWh not bought on the 1st, less the inverter: 24 hours, or the 12 before the reading.
    await showSavings(testNow);
    expect(find.text('4,40 €'), findsOneWidget);
    await showSavings(DateTime(2026, 7, 1, 12));
    expect(find.text('4,70 €'), findsOneWidget);
  });

  testWidgets('says that the energy used at home includes the inverter', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
    );
    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();

    expect(find.text("Comprende l'inverter della batteria, circa 1,2 kWh al giorno."), findsOneWidget);
  });

  testWidgets('prices must make sense', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
    );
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
        prices: PriceList.single(const EnergyPrices(buy: 0.3, sell: 0.1)),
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

  testWidgets('coming back to the app reads the history again', (tester) async {
    final repository = FakePlantRepository(onPeriod: _reading);
    await pumpApp(tester, settings: bothAccounts, repository: repository);
    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();
    repository.asked.clear();

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(repository.asked, contains(Period.day(DateTime(2026, 7, 14))));
  });

  testWidgets('coming back in another month moves history and savings to it', (tester) async {
    var now = testNow;
    final repository = FakePlantRepository(onPeriod: _reading);
    await pumpApp(
      tester,
      settings: bothAccounts.withPrices(PriceList.single(const EnergyPrices(buy: 0.3, sell: 0.1))),
      repository: repository,
      now: () => now,
    );
    for (final tab in ['Storico', 'Risparmio']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }

    now = DateTime(2026, 8, 3, 9);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('agosto 2026'), findsOneWidget);

    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 agosto 2026'), findsOneWidget);
  });

  testWidgets('table numbers say what they are to a screen reader', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading),
    );

    await tester.tap(find.text('Vedi i numeri'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Prodotta 1,0 kWh'), findsNWidgets(16));
  });

  Future<void> openHistory(WidgetTester tester, {String? kind, FakePlantRepository? repository}) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: repository ?? FakePlantRepository(onPeriod: _reading),
    );
    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();
    if (kind != null) {
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('history groups the chart by week', (tester) async {
    await openHistory(tester, kind: 'Settimana');

    expect(find.text('13 – 19 luglio 2026'), findsOneWidget);
    expect(find.text('3,0 kWh'), findsWidgets, reason: 'Monday to Wednesday');
    expect(find.text('lun'), findsOneWidget);

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    expect(find.text('6 – 12 luglio 2026'), findsOneWidget);
  });

  testWidgets('swiping the chart moves through time, never into the future', (tester) async {
    await openHistory(tester, kind: 'Settimana');
    final chart = find.byType(EnergyChart);

    await tester.fling(chart, const Offset(250, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('6 – 12 luglio 2026'), findsOneWidget);

    for (var i = 0; i < 2; i++) {
      await tester.fling(chart, const Offset(-250, 0), 1000);
      await tester.pumpAndSettle();
    }
    expect(find.text('13 – 19 luglio 2026'), findsOneWidget);
  });

  testWidgets('a date can be picked for a week too', (tester) async {
    await openHistory(tester, kind: 'Settimana');

    await tester.tap(find.text('13 – 19 luglio 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('29 giugno – 5 luglio 2026'), findsOneWidget);
  });

  testWidgets('from this year to months it opens the current one', (tester) async {
    await openHistory(tester, kind: 'Anno');

    await tester.tap(find.text('Mese'));
    await tester.pumpAndSettle();

    expect(find.text('luglio 2026'), findsOneWidget);
  });

  testWidgets('the battery shows its charge in kWh and its capacity', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: _reading,
        liveReading: const LiveReading(
          solar: SourceReading(),
          fox: SourceReading(value: FoxLive(batteryLevel: 65)),
        ),
        capacity: const SourceReading(value: 10.4),
      ),
    );

    expect(find.text('65%'), findsOneWidget);
    expect(find.textContaining('circa 6,8 di 10,4 kWh'), findsOneWidget);
  });

  testWidgets('without a current charge only the capacity is shown', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: _reading, capacity: const SourceReading(value: 10.4)),
    );

    expect(find.textContaining('capacità 10,4 kWh'), findsOneWidget);
    expect(find.textContaining(RegExp(r'circa .* di ')), findsNothing);
  });

  testWidgets('says when the capacity could not be read', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: _reading,
        capacity: const SourceReading(error: NetworkApiException(ApiService.foxEss)),
      ),
    );

    expect(find.textContaining('Capacità della batteria non disponibile'), findsOneWidget);
  });

  testWidgets('a period without data can be swiped away', (tester) async {
    await openHistory(
      tester,
      kind: 'Mese',
      repository: FakePlantRepository(
        onPeriod: (_) => const PeriodReading(
          solar: SourceReading(error: NetworkApiException(ApiService.solarEdge)),
          fox: SourceReading(error: NetworkApiException(ApiService.foxEss)),
        ),
      ),
    );

    await tester.fling(find.text('Prodotta'), const Offset(250, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('giugno 2026'), findsOneWidget);
  });

  testWidgets('a partly readable week names no saved date that does not exist', (tester) async {
    await openHistory(
      tester,
      kind: 'Settimana',
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: SourceReading(
            value: _reading(p).solar.value!.skip(1).toList(),
            error: const NetworkApiException(ApiService.solarEdge),
          ),
          fox: _reading(p).fox,
        ),
      ),
    );

    expect(find.textContaining('SolarEdge: servizio non raggiungibile.'), findsOneWidget);
    expect(find.textContaining('salvati'), findsNothing);
    expect(find.textContaining('la produzione non è disponibile'), findsNothing);
    expect(find.textContaining('Manca un giorno'), findsOneWidget);
  });

  testWidgets('touching the chart shows the nearest day, and keeps showing it', (tester) async {
    await openHistory(tester, kind: 'Settimana');
    final chart = tester.getRect(find.byType(BarChart));
    final lastSlot = chart.right - 5;
    final firstSlot = chart.left + chartAxisWidth + 7;
    final slot = (lastSlot - firstSlot) / 6;

    // A little before Tuesday, high above its bars.
    await tester.tapAt(Offset(firstSlot + slot * 0.7, chart.top + 5));
    await tester.pumpAndSettle();
    expect(find.text('martedì 14: prodotta 1,0 kWh, consumata 1,0 kWh'), findsOneWidget);

    await tester.tapAt(Offset(lastSlot, chart.center.dy));
    await tester.pumpAndSettle();
    expect(find.textContaining('mercoledì 15: '), findsOneWidget, reason: 'Sunday is still to come');

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mercoledì'), findsNothing, reason: 'another week, nothing touched yet');
  });

  testWidgets('each of the thin bars of a month can be read', (tester) async {
    await openHistory(tester, kind: 'Mese');
    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    final chart = tester.getRect(find.byType(BarChart));
    final groups = tester.widget<BarChart>(find.byType(BarChart)).data.barGroups;
    final half = groups.first.width / 2;
    final slot = (chart.width - chartAxisWidth - 2 * half) / 29;

    for (final day in [1, 2, 17, 30]) {
      await tester.tapAt(Offset(chart.left + chartAxisWidth + half + slot * (day - 1), chart.center.dy));
      await tester.pumpAndSettle();
      expect(find.textContaining('$day giugno: '), findsOneWidget);
    }
  });

  testWidgets('coming back to the app tries again to read the capacity', (tester) async {
    final repository = FakePlantRepository(
      onPeriod: _reading,
      capacity: const SourceReading(error: NetworkApiException(ApiService.foxEss)),
    );
    await pumpApp(tester, settings: bothAccounts, repository: repository);

    repository.capacity = const SourceReading(value: 10.4);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('capacità 10,4 kWh'), findsOneWidget);
  });

  testWidgets('thousands stay on one line on the axis of a year', (tester) async {
    await openHistory(
      tester,
      kind: 'Anno',
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: SourceReading(
            savedAt: testNow,
            value: [for (final b in p.buckets) SiteEnergyReading(start: b, production: 1500)],
          ),
          fox: const SourceReading(),
        ),
      ),
    );

    expect(tester.getSize(find.text('2.000')).height, tester.getSize(find.text('500')).height);
  });

  testWidgets('with complete totals, missing hours concern only the chart', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: _reading(p).solar,
          fox: SourceReading(
            value: foxReport(length: p.length, unknown: {3, 4}),
            savedAt: testNow,
          ),
          total: const DayTotal(
            production: 20,
            slot: EnergySlot(production: 20, gridImport: 2, gridExport: 0, batteryCharge: 0, batteryDischarge: 0),
          ),
        ),
      ),
    );

    expect(find.text('22,0 kWh'), findsWidgets);
    expect(find.textContaining('Nel grafico mancano 2 ore'), findsOneWidget);
    expect(find.textContaining('parziali'), findsNothing);
  });

  testWidgets('says when the hours hold much less energy than the day', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: _reading(p).solar,
          fox: _reading(p).fox,
          total: const DayTotal(
            production: 20,
            slot: EnergySlot(production: 20, gridImport: 10, gridExport: 0, batteryCharge: 0, batteryDischarge: 0),
          ),
        ),
      ),
    );

    expect(find.textContaining('Nel grafico mancano almeno 6,0 kWh'), findsOneWidget);
  });

  testWidgets('says when the totals of the day are only the sum of its hours', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (p) => PeriodReading(
          solar: _reading(p).solar,
          fox: _reading(p).fox,
          total: const DayTotal(production: null, slot: null),
        ),
      ),
    );

    expect(find.textContaining('Totali ricavati dalle singole ore'), findsOneWidget);
  });
}
