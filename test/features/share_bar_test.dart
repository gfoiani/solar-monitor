import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/l10n/app_localizations.dart';
import 'package:solar_monitor/shared/share_bar.dart';

const _sun = Color(0xFF010101);
const _grid = Color(0xFF020202);
const _battery = Color(0xFF030303);

Finder _segment(Color color) => find.byWidgetPredicate(
  (w) =>
      w is DecoratedBox &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).color == color &&
      (w.decoration as BoxDecoration).borderRadius == BorderRadius.circular(4),
);

Future<void> _pump(WidgetTester tester, ShareBar bar) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('it'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    home: Scaffold(body: bar),
  ),
);

void main() {
  testWidgets('segments are visible and as wide as their share', (tester) async {
    await _pump(
      tester,
      const ShareBar(
        headline: 'rimasta in casa',
        kept: [
          SharePart(label: 'Sole', kwh: 3, color: _sun),
          SharePart(label: 'Batteria', kwh: 0, color: _battery),
        ],
        left: SharePart(label: 'Rete', kwh: 1, color: _grid),
      ),
    );

    final sun = tester.getSize(_segment(_sun));
    final grid = tester.getSize(_segment(_grid));
    expect(sun.height, 28);
    expect(sun.width / grid.width, closeTo(3, 0.05));
    expect(_segment(_battery), findsNothing, reason: 'an empty part is named but has no segment');
    expect(find.text('Batteria'), findsOneWidget);
  });

  testWidgets('the percentages add up to 100, and two of them to the big one', (tester) async {
    await _pump(
      tester,
      const ShareBar(
        headline: 'non comprata',
        kept: [
          SharePart(label: 'Sole', kwh: 2.7, color: _sun),
          SharePart(label: 'Batteria', kwh: 2.7, color: _battery),
        ],
        left: SharePart(label: 'Rete', kwh: 4.1, color: _grid),
      ),
    );

    for (final percent in ['57%', '29%', '28%', '43%']) {
      expect(find.text(percent), findsOneWidget);
    }
  });

  testWidgets('without energy no percentage is made up', (tester) async {
    await _pump(
      tester,
      const ShareBar(
        headline: 'non comprata',
        kept: [SharePart(label: 'Sole', kwh: 0, color: _sun)],
        left: SharePart(label: 'Rete', kwh: 0, color: _grid),
      ),
    );

    expect(find.text('n.d.'), findsNWidgets(3));
    expect(find.textContaining('%'), findsNothing);
  });
}
