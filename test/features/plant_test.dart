import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/battery_plant.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_plant.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';
import 'package:solar_monitor/core/energy/period.dart';

import 'helpers.dart';

final _solar = SolarPlant(
  peakPowerKw: 5.25,
  installedOn: DateTime(2021, 5, 14),
  panelCount: 14,
  panelModel: 'Mono 400 W',
  inverters: const [(model: 'SE5000H', powerKw: 5)],
  co2SavedKg: 7421.638,
  isOnline: true,
  alertCount: 0,
);
const _battery = BatteryPlant(
  inverterModel: 'AC1-3.0-E',
  inverterPowerKw: 3,
  status: FoxStatus.online,
  faultCount: 0,
  capacityKwh: 10.24,
  moduleCount: 4,
  moduleModel: 'HV2600',
  cycles: 321,
  minChargePercent: 10,
);

SourceReading<T> _now<T extends Object>(T value) => SourceReading(value: value, savedAt: testNow);

List<PanelEnergy> _panels(List<double?> energies) => [
  for (final (i, kwh) in energies.indexed) PanelEnergy(name: '1.0.${i + 1}', kwh: kwh),
];

FakePlantRepository _plant({
  SourceReading<SolarPlant>? solar,
  SourceReading<BatteryPlant>? battery,
  SourceReading<List<PanelEnergy>> Function(Period)? onPanels,
}) => FakePlantRepository(
  onPeriod: (_) => const PeriodReading(solar: SourceReading(), fox: SourceReading()),
  plantDetails: PlantDetails(solar: solar ?? _now(_solar), battery: battery ?? _now(_battery)),
  onPanels: onPanels ?? (_) => _now(_panels([100, 104, 96])),
);

Future<void> _open(WidgetTester tester, FakePlantRepository plant, {AppSettings settings = bothAccounts}) async {
  await pumpApp(tester, settings: settings, repository: plant);
  await tester.tap(find.text('Impianto'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says what the plant is made of', (tester) async {
    await _open(tester, _plant());

    for (final text in [
      '5,25 kW',
      '14 maggio 2021',
      '14 × Mono 400 W',
      'SE5000H, 5 kW',
      '7.422 kg',
      '10,24 kWh',
      '4 × HV2600',
      'AC1-3.0-E, 3 kW',
      '321',
      '10%',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('In linea, nessun avviso'), findsNWidgets(2));
  });

  testWidgets('what nobody said is n.d., not zero', (tester) async {
    await _open(tester, _plant(solar: _now(const SolarPlant(peakPowerKw: 4)), battery: _now(const BatteryPlant())));

    expect(find.text('4 kW'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(find.text('In linea, nessun avviso'), findsNothing);
    expect(find.text('n.d.'), findsAtLeastNWidgets(8));
  });

  testWidgets('points to the app of the service that has something to say', (tester) async {
    await _open(
      tester,
      _plant(
        solar: _now(const SolarPlant(isOnline: true, alertCount: 2)),
        battery: _now(const BatteryPlant(status: FoxStatus.fault)),
      ),
    );

    expect(find.text("2 avvisi aperti: guarda nell'app mySolarEdge"), findsOneWidget);
    expect(find.text("Segnala un guasto: guarda nell'app FoxCloud"), findsOneWidget);
  });

  testWidgets('tells offline from fine, and alerts nobody could read from none', (tester) async {
    await _open(
      tester,
      _plant(
        solar: _now(const SolarPlant(isOnline: true)),
        battery: _now(const BatteryPlant(status: FoxStatus.offline)),
      ),
    );

    expect(find.text('In linea'), findsOneWidget);
    expect(find.text('Non in linea: i dati potrebbero essere fermi'), findsOneWidget);
  });

  testWidgets('tells faults nobody could read from none', (tester) async {
    await _open(tester, _plant(battery: _now(const BatteryPlant(status: FoxStatus.online))));

    expect(find.text('In linea'), findsOneWidget);
    expect(find.text('In linea, nessun avviso'), findsOneWidget, reason: 'only the panels');
  });

  testWidgets('a saved copy keeps the facts but not the state, which may have changed', (tester) async {
    await _open(
      tester,
      _plant(
        solar: SourceReading(
          value: _solar,
          savedAt: DateTime(2026, 7, 14, 9),
          error: const NetworkApiException(ApiService.solarEdge),
        ),
      ),
    );

    expect(find.textContaining('Vedi i dati salvati il 14 luglio'), findsOneWidget);
    expect(find.text('5,25 kW'), findsOneWidget);
    expect(find.text('In linea, nessun avviso'), findsOneWidget, reason: 'only the battery');
  });

  testWidgets('without FoxESS it shows the panels alone', (tester) async {
    await _open(
      tester,
      _plant(battery: const SourceReading()),
      settings: AppSettings(solarEdge: bothAccounts.solarEdge),
    );

    expect(find.text('FoxESS non è collegato: mancano i dati della batteria.'), findsOneWidget);
    expect(find.text('Capacità'), findsNothing);
    expect(find.text('5,25 kW'), findsOneWidget);
  });

  group('the panels', () {
    testWidgets('stand next to each other, best first', (tester) async {
      await _open(tester, _plant());

      expect(find.text('Nessun pannello è molto sotto gli altri.'), findsOneWidget);
      final tops = [
        for (final name in ['1.0.2', '1.0.1', '1.0.3']) tester.getTopLeft(find.text(name)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('+4%'), findsOneWidget);
      expect(find.text('−4%'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('a weak one is counted and marked', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(_panels([100, 100, 100, 60]))));

      expect(find.textContaining('Un pannello produce almeno il 25% in meno'), findsOneWidget);
      expect(find.text('−40%'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(2), reason: 'the sentence and the panel');
    });

    testWidgets('one without data is not passed off as fine', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(_panels([100, 100, null]))));

      expect(find.textContaining('Di un pannello mancano i dati'), findsOneWidget);
      expect(find.text('Nessun pannello è molto sotto gli altri.'), findsNothing);
    });

    testWidgets('a weak one and one without data are both said', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(_panels([100, 100, 100, 60, null, null]))));

      expect(find.textContaining('Un pannello produce almeno il 25% in meno'), findsOneWidget);
      expect(find.textContaining('Di 2 pannelli mancano i dati'), findsOneWidget);
    });

    testWidgets('a weak one is marked for screen readers too', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(_panels([100, 100, 100, 60]))));

      expect(find.bySemanticsLabel(RegExp(r'1\.0\.4\s+Molto sotto gli altri')), findsOneWidget);
    });

    testWidgets('open on a year with at least a month in it', (tester) async {
      final asked = <Period>[];
      await _open(
        tester,
        _plant(
          onPanels: (period) {
            asked.add(period);
            return _now(_panels([100, 100]));
          },
        ),
      );
      expect(asked.toSet(), {Period.year(DateTime(2026))});

      await scrollAndTap(tester, find.text('Mese'));
      expect(asked.last, Period.month(DateTime(2026, 6)), reason: 'thirty days before 15 July');
    });

    testWidgets('a period with too little energy says so', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(_panels([0.5, 0.1]))));

      expect(find.textContaining('Troppo poca energia'), findsOneWidget);
      expect(find.text('1.0.1'), findsNothing);
    });

    testWidgets('a failure is said, and a saved copy is dated', (tester) async {
      const error = NetworkApiException(ApiService.solarEdge);
      final plant = _plant(onPanels: (_) => const SourceReading(error: error));
      await _open(tester, plant);
      expect(find.textContaining('il confronto tra i pannelli non è disponibile'), findsOneWidget);

      plant.onPanels = (_) => SourceReading(value: _panels([100, 90]), savedAt: DateTime(2026, 7, 14, 9), error: error);
      await scrollAndTap(tester, find.text('Mese'));
      expect(find.textContaining('Vedi i dati salvati il 14 luglio'), findsOneWidget);
      expect(find.text('1.0.1'), findsOneWidget);
    });

    testWidgets('a plant that does not measure them one by one has no such card', (tester) async {
      await _open(tester, _plant(onPanels: (_) => _now(const <PanelEnergy>[])));

      expect(find.text('Confronto tra i pannelli'), findsNothing);
      expect(find.text('5,25 kW'), findsOneWidget);
    });
  });
}
