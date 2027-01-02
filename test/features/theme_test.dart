import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/shared/energy_colors.dart';

import 'helpers.dart';

Brightness _shown(WidgetTester tester) => Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

Future<void> _openThemes(WidgetTester tester) async {
  await scrollAndTap(tester, find.byIcon(Icons.settings_outlined));
  await scrollAndTap(tester, find.byIcon(Icons.brightness_6_outlined));
}

class _UnreadableStore extends InMemoryKeyValueStore {
  @override
  Future<String?> read(String key) => throw const StorageException();
}

void main() {
  final repository = FakePlantRepository(
    onPeriod: (_) => const PeriodReading(solar: SourceReading(), fox: SourceReading()),
  );

  Future<void> pump(WidgetTester tester, {KeyValueStore? preferences}) =>
      pumpApp(tester, settings: bothAccounts, repository: repository, preferenceStore: preferences);

  testWidgets('follows the phone, also when it changes', (tester) async {
    await pump(tester);
    expect(_shown(tester), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();

    expect(_shown(tester), Brightness.dark);
  });

  testWidgets('a theme chosen in the settings changes the app at once and is remembered', (tester) async {
    final preferences = InMemoryKeyValueStore();
    await pump(tester, preferences: preferences);
    await _openThemes(tester);

    await scrollAndTap(tester, find.text('Scuro'));
    expect(_shown(tester), Brightness.dark);
    await goBack(tester);
    expect(find.text('Scuro'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, preferences: preferences);
    expect(_shown(tester), Brightness.dark);
  });

  testWidgets('a chosen theme wins over the one of the phone, until the phone is chosen again', (tester) async {
    await pump(tester);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _openThemes(tester);

    await scrollAndTap(tester, find.text('Chiaro'));
    expect(_shown(tester), Brightness.light);

    await scrollAndTap(tester, find.text('Tema del telefono'));
    expect(_shown(tester), Brightness.dark);
  });

  testWidgets('erasing everything keeps the theme', (tester) async {
    await pump(tester);
    await _openThemes(tester);
    await scrollAndTap(tester, find.text('Scuro'));
    await goBack(tester);
    await scrollAndTap(tester, find.text('Cancella tutti i dati'));
    await scrollAndTap(tester, find.text('Cancella'));

    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    expect(_shown(tester), Brightness.dark);
  });

  testWidgets('says so when the choice cannot be saved', (tester) async {
    await pump(tester, preferences: FailingStore()..failsToWrite = true);
    await _openThemes(tester);
    await scrollAndTap(tester, find.text('Scuro'));

    expect(_shown(tester), Brightness.light);
    expect(find.textContaining('Riavvialo e riprova.'), findsOneWidget);
  });

  testWidgets('a choice that cannot be read does not stop the app', (tester) async {
    await pump(tester, preferences: _UnreadableStore());

    expect(find.text('Oggi'), findsOneWidget);
    expect(_shown(tester), Brightness.light);
  });

  // An update must find what the version before it saved.
  for (final (code, brightness) in [('light', Brightness.light), ('dark', Brightness.dark)]) {
    testWidgets('reads the saved theme: $code', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = switch (brightness) {
        Brightness.light => Brightness.dark,
        Brightness.dark => Brightness.light,
      };
      final preferences = InMemoryKeyValueStore();
      await preferences.write('theme', code);
      await pump(tester, preferences: preferences);

      expect(_shown(tester), brightness);
    });
  }

  testWidgets('the navigation bar of Android follows the app, not the phone', (tester) async {
    await pump(tester);
    await _openThemes(tester);

    await scrollAndTap(tester, find.text('Scuro'));
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.light);
    expect(SystemChrome.latestStyle?.systemNavigationBarColor, appTheme(Brightness.dark).scaffoldBackgroundColor);

    // From Android 15 the system would lay its own light veil over a dark app.
    expect(SystemChrome.latestStyle?.systemNavigationBarContrastEnforced, isFalse);

    await scrollAndTap(tester, find.text('Chiaro'));
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.dark);
    expect(SystemChrome.latestStyle?.systemNavigationBarColor, appTheme(Brightness.light).scaffoldBackgroundColor);
  });
}
