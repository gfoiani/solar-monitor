import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';

import '../fixtures.dart';
import 'helpers.dart';

Future<void> _pump(
  WidgetTester tester, {
  double? sun,
  double? bought,
  double textScale = 1,
  Size size = const Size(400, 2400),
}) =>
    pumpApp(
      tester,
      settings: bothAccounts,
      textScale: textScale,
      size: size,
      repository: FakePlantRepository(
        onPeriod: (period) => PeriodReading(
          solar: const SourceReading(value: []),
          fox: SourceReading(value: foxReport(length: period.length)),
        ),
        liveReading: LiveReading(
          solar: SourceReading(value: sun, savedAt: testNow),
          fox: SourceReading(
            savedAt: testNow,
            value: bought == null
                ? null
                : FoxLive(gridImport: bought, gridExport: 0, batteryCharge: 0, batteryDischarge: 0, batteryLevel: 50),
          ),
        ),
      ),
    );

void main() {
  testWidgets('by day, with enough sun, it shows production and self-consumption', (tester) async {
    await _pump(tester, sun: 3, bought: 0);

    expect(find.text('Pannelli in produzione'), findsOneWidget);
    expect(find.text('Autoconsumo'), findsOneWidget);
    expect(find.text('Il sole copre tutti i consumi.'), findsOneWidget);
  });

  testWidgets('by night it shows still panels and energy from the grid', (tester) async {
    await _pump(tester, sun: 0, bought: 1);

    expect(find.text('Pannelli fermi'), findsOneWidget);
    expect(find.text('Prelievo dalla rete'), findsOneWidget);
  });

  testWidgets('with too little sun it says that a part comes from the grid', (tester) async {
    await _pump(tester, sun: 1, bought: 1);

    expect(find.text('Autoconsumo e rete'), findsOneWidget);
  });

  testWidgets('a service that does not answer gets no badge', (tester) async {
    await _pump(tester, sun: 3);

    expect(find.text('Pannelli in produzione'), findsOneWidget);
    expect(find.text('Autoconsumo'), findsNothing);
    expect(find.text('Prelievo dalla rete'), findsNothing);
  });

  testWidgets('the badges fit a small phone with very large text', (tester) async {
    await _pump(tester, sun: 3, bought: 1, textScale: 2, size: const Size(320, 640));

    expect(tester.takeException(), isNull);
  });
}
