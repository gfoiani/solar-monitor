import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/shared/energy_chart.dart';

import '../fixtures.dart';
import 'helpers.dart';

/// Each step makes 40 kWh and uses 1.
PeriodReading _reading(Period period) => PeriodReading(
  solar: SourceReading(
    savedAt: testNow,
    value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 40)],
  ),
  fox: SourceReading(
    savedAt: testNow,
    value: foxReport(length: period.length, gridExport: 39),
  ),
);

const _hint = 'Tocca il grafico per leggere i valori';
const _wednesday = 'mercoledì 15: prodotta 40,0 kWh, consumata 1,0 kWh';

Future<void> _openWeek(
  WidgetTester tester, {
  PeriodReading Function(Period)? reading,
  double textScale = 1,
  Size size = const Size(400, 2400),
}) async {
  await pumpApp(
    tester,
    textScale: textScale,
    size: size,
    settings: bothAccounts,
    repository: FakePlantRepository(onPeriod: reading ?? _reading),
  );
  for (final label in ['Storico', 'Settimana']) {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
}

/// Wednesday, the last day with data.
Offset _lastBar(WidgetTester tester) {
  final chart = tester.getRect(find.byType(BarChart));
  return Offset(chart.right - 5, chart.center.dy);
}

Future<void> _tapLastBar(WidgetTester tester) async {
  await tester.tapAt(_lastBar(tester));
  await tester.pumpAndSettle();
}

BarChartData _chart(WidgetTester tester) => tester.widget<BarChart>(find.byType(BarChart)).data;

List<BarChartRodData> _rods(WidgetTester tester) => [for (final group in _chart(tester).barGroups) ...group.barRods];

bool _isFaded(BarChartRodData rod) => rod.color!.a < 1;

Finder _series(String name) => find.widgetWithText(FilterChip, '$name (kWh)');

Future<void> _tapSeries(WidgetTester tester, String name) async {
  await tester.tap(_series(name));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('touching the same bar again brings the whole chart back', (tester) async {
    await _openWeek(tester);
    await _tapLastBar(tester);
    expect(find.text(_wednesday), findsOneWidget);
    expect(_rods(tester).where(_isFaded), hasLength(12));

    await _tapLastBar(tester);

    expect(find.text(_hint), findsOneWidget);
    expect(_rods(tester).where(_isFaded), isEmpty);
  });

  testWidgets('a button next to the values brings the whole chart back', (tester) async {
    await _openWeek(tester);
    expect(find.byTooltip('Mostra tutto il grafico'), findsNothing);
    await _tapLastBar(tester);

    await tester.tap(find.byTooltip('Mostra tutto il grafico'));
    await tester.pumpAndSettle();

    expect(find.text(_hint), findsOneWidget);
    expect(_rods(tester).where(_isFaded), isEmpty);
  });

  testWidgets('choosing a bar does not move the chart', (tester) async {
    await _openWeek(tester);
    final before = tester.getRect(find.byType(BarChart));

    await _tapLastBar(tester);

    expect(tester.getRect(find.byType(BarChart)), before);
  });

  testWidgets('choosing a bar does not move the chart with very large text', (tester) async {
    // The letters of the test font are about twice as wide as the real ones.
    await _openWeek(tester, textScale: 2, size: const Size(720, 3000));
    final before = tester.getRect(find.byType(BarChart));

    await _tapLastBar(tester);

    expect(find.text(_wednesday), findsOneWidget);
    expect(tester.getRect(find.byType(BarChart)), before);
  });

  testWidgets('a long press on the chosen bar keeps it', (tester) async {
    await _openWeek(tester);
    await _tapLastBar(tester);

    await tester.longPressAt(_lastBar(tester));
    await tester.pumpAndSettle();

    expect(find.text(_wednesday), findsOneWidget);
  });

  testWidgets('touching the name of a series hides it and shows it again', (tester) async {
    await _openWeek(tester);
    final wholeHeight = _chart(tester).maxY;
    expect(_rods(tester), hasLength(14));

    await _tapSeries(tester, 'Prodotta');

    expect(_rods(tester), hasLength(7));
    expect(_rods(tester).map((r) => r.toY).reduce((a, b) => a > b ? a : b), 1);
    expect(_chart(tester).maxY, lessThan(wholeHeight), reason: 'small values use the whole height');
    expect(tester.widget<FilterChip>(_series('Prodotta')).selected, isFalse);

    await _tapSeries(tester, 'Prodotta');
    expect(_rods(tester), hasLength(14));
    expect(tester.widget<FilterChip>(_series('Prodotta')).selected, isTrue);
  });

  testWidgets('the values of a bar leave out the hidden series', (tester) async {
    await _openWeek(tester);
    await _tapLastBar(tester);

    await _tapSeries(tester, 'Prodotta');
    expect(find.text('mercoledì 15: consumata 1,0 kWh'), findsOneWidget);

    await _tapSeries(tester, 'Prodotta');
    await _tapSeries(tester, 'Consumata');
    expect(find.text('mercoledì 15: prodotta 40,0 kWh'), findsOneWidget);
  });

  testWidgets('hiding the only series left brings the other one back', (tester) async {
    await _openWeek(tester);
    await _tapSeries(tester, 'Prodotta');

    await _tapSeries(tester, 'Consumata');

    expect(_rods(tester), hasLength(7));
    expect(_rods(tester).first.toY, 40);
  });

  testWidgets('a hidden series stays hidden in the other periods', (tester) async {
    await _openWeek(tester);
    await _tapSeries(tester, 'Prodotta');

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();

    expect(_rods(tester), hasLength(7));
    expect(_rods(tester).first.toY, 1);
  });

  testWidgets('each bar can still be picked with one series', (tester) async {
    await _openWeek(tester);
    await _tapSeries(tester, 'Consumata');
    final chart = tester.getRect(find.byType(BarChart));
    final half = _chart(tester).barGroups.first.width / 2;
    final slot = (chart.width - chartAxisWidth - 2 * half) / 6;

    for (final (index, day) in ['lunedì 13', 'martedì 14', 'mercoledì 15'].indexed) {
      await tester.tapAt(Offset(chart.left + chartAxisWidth + half + slot * index, chart.center.dy));
      await tester.pumpAndSettle();
      expect(find.textContaining('$day: '), findsOneWidget);
    }
  });

  testWidgets('without consumption, production is shown even if it was hidden', (tester) async {
    var hasFox = true;
    await _openWeek(
      tester,
      reading: (p) => hasFox ? _reading(p) : PeriodReading(solar: _reading(p).solar, fox: const SourceReading()),
    );
    await _tapSeries(tester, 'Prodotta');
    hasFox = false;

    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();

    expect(find.byType(FilterChip), findsNothing);
    expect(_rods(tester), hasLength(7));
    expect(_rods(tester).first.toY, 40);
  });
}
