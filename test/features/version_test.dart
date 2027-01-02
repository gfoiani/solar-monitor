import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/providers.dart';

import 'helpers.dart';

void main() {
  final repository = FakePlantRepository(
    onPeriod: (_) => const PeriodReading(solar: SourceReading(), fox: SourceReading()),
  );

  Future<void> openSettings(WidgetTester tester, Future<String> Function() version) async {
    await pumpApp(tester, settings: bothAccounts, repository: repository, appVersion: version);
    await scrollAndTap(tester, find.byIcon(Icons.settings_outlined));
  }

  testWidgets('the settings end with the version in use', (tester) async {
    await openSettings(tester, () async => '1.2.3');

    expect(find.text('Versione 1.2.3'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Versione 1.2.3')).dy,
      greaterThan(tester.getBottomLeft(find.text('Cancella tutti i dati')).dy),
    );
  });

  testWidgets('a version that cannot be read is left out, and the settings still work', (tester) async {
    await openSettings(tester, () => Future.error(PlatformException(code: 'unavailable')));

    expect(find.textContaining('Versione'), findsNothing);
    expect(find.text('Cancella tutti i dati'), findsOneWidget);
  });

  test('the version is the one of the installed app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    PackageInfo.setMockInitialValues(
      appName: 'Solar Monitor',
      packageName: 'test',
      version: '4.5.6',
      buildNumber: '7',
      buildSignature: '',
    );

    expect(await installedVersion(), '4.5.6');
  });
}
