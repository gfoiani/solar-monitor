import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/production_history.dart';

import 'helpers.dart';

/// From 25 February 2024: 100 kWh a month in 2024, 200 in 2025, 190 in 2026.
final _history = ProductionHistory(
  since: DateTime(2024, 2, 25),
  months: {
    for (final (year, kwh) in [(2024, 100.0), (2025, 200.0), (2026, 190.0)])
      for (var month = 1; month <= 12; month++) DateTime(year, month): kwh,
  },
);

Future<void> _open(WidgetTester tester, SourceReading<ProductionHistory> history, String kind) async {
  await pumpApp(
    tester,
    settings: bothAccounts,
    repository: FakePlantRepository(
      onPeriod: (_) => const PeriodReading(solar: SourceReading(), fox: SourceReading()),
      history: history,
    ),
  );
  await tester.tap(find.text('Storico'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(kind));
  await tester.pumpAndSettle();
}

void main() {
  final reading = SourceReading(value: _history, savedAt: testNow);

  testWidgets('a year stands next to the others, and says which are not whole', (tester) async {
    await _open(tester, reading, 'Anno');

    expect(find.text('Produzione negli anni'), findsOneWidget);
    expect(find.text('1.100 kWh'), findsOneWidget);
    expect(find.text('2.400 kWh'), findsOneWidget);
    expect(find.text('dati incompleti'), findsOneWidget);
    expect(find.text('finora'), findsOneWidget);
    expect(find.textContaining('rispetto al'), findsNothing, reason: '2026 is going on');
  });

  testWidgets('a month stands next to the same month of the other years', (tester) async {
    await _open(tester, reading, 'Mese');
    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();

    for (final year in [2024, 2025]) {
      expect(find.text('giugno $year'), findsOneWidget);
    }
    expect(find.text('5% in meno rispetto al 2025'), findsOneWidget);
    expect(find.text('190 kWh'), findsOneWidget);
  });

  testWidgets('an old copy does not take the month it was read in for a whole one', (tester) async {
    const error = NetworkApiException(ApiService.solarEdge);
    await _open(tester, SourceReading(value: _history, savedAt: DateTime(2026, 6, 10), error: error), 'Mese');
    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();

    expect(find.text('giugno 2025'), findsOneWidget);
    expect(find.text('finora'), findsOneWidget);
    expect(find.textContaining('rispetto al'), findsNothing);
  });

  testWidgets('a day has no such card', (tester) async {
    await _open(tester, reading, 'Giorno');

    expect(find.text('Produzione negli anni'), findsNothing);
  });

  testWidgets('one year alone has nothing to be compared with', (tester) async {
    final history = ProductionHistory(since: DateTime(2026), months: {DateTime(2026): 100});
    await _open(tester, SourceReading(value: history, savedAt: testNow), 'Anno');

    expect(find.text('Produzione negli anni'), findsNothing);
  });

  testWidgets('a failure is said, and a saved copy is dated', (tester) async {
    const error = NetworkApiException(ApiService.solarEdge);
    await _open(tester, const SourceReading(error: error), 'Anno');
    expect(find.textContaining('il confronto tra gli anni non è disponibile'), findsOneWidget);

    await _open(tester, SourceReading(value: _history, savedAt: DateTime(2026, 7, 14, 9), error: error), 'Anno');
    expect(find.textContaining('Vedi i dati salvati il 14 luglio'), findsOneWidget);
    expect(find.text('2.400 kWh'), findsOneWidget);
  });
}
