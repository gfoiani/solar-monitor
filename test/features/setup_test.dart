import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/rejected_login_store.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/prices.dart';

import '../fixtures.dart';
import 'helpers.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

http.Response _foxDevices(List<String> serials) => jsonResponse({
  'errno': 0,
  'result': {
    'data': [
      for (final serial in serials) {'deviceSN': serial, 'deviceType': 'Modello $serial', 'hasBattery': true},
    ],
  },
});

MockClient _fox(List<String> serials) =>
    MockClient((r) async => r.url.path == '/op/v0/device/list' ? _foxDevices(serials) : http.Response('', 500));

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.text('Verifica e salva'));
  await tester.pumpAndSettle();
}

/// Refuses to change the settings, and nothing else.
class _SettingsLockedStore extends InMemoryKeyValueStore {
  bool isLocked = false;

  @override
  Future<void> write(String key, String value) =>
      isLocked && key == SettingsStore.storageKey ? throw const StorageException() : super.write(key, value);
}

void main() {
  testWidgets('the first start asks for the accounts', (tester) async {
    await pumpApp(tester);

    expect(find.text('Collega l\'impianto'), findsOneWidget);
    expect(_field('Password SolarEdge'), findsOneWidget);
  });

  testWidgets('says where to find each credential, with the steps only on request', (tester) async {
    await pumpApp(tester);
    expect(find.text('Quella con cui entri nell\'app mySolarEdge'), findsOneWidget);
    expect(find.text('La stessa dell\'app mySolarEdge'), findsOneWidget);
    expect(find.textContaining('/site/1234567/'), findsNothing);

    await tester.tap(find.text('Dove trovo questi dati?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('/site/1234567/'), findsOneWidget);

    await tester.tap(find.text('Dove trovo la chiave?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('developer-eu.foxesscloud.com/apiKeys'), findsOneWidget);
    expect(find.textContaining('Generate API Key'), findsOneWidget);
  });

  testWidgets('the steps fit a small phone with very large text', (tester) async {
    await pumpApp(tester, textScale: 2, size: const Size(340, 640));
    for (final question in ['Dove trovo questi dati?', 'Dove trovo la chiave?']) {
      await tester.ensureVisible(find.text(question));
      await tester.pumpAndSettle();
      await tester.tap(find.text(question));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('wants at least one service, and a complete SolarEdge login', (tester) async {
    await pumpApp(tester);

    await _submit(tester);
    expect(find.textContaining('almeno uno dei due servizi'), findsOneWidget);

    await tester.enterText(_field('Email SolarEdge'), 'me@example.com');
    await tester.enterText(_field('Site ID SolarEdge'), 'casa');
    await _submit(tester);
    expect(find.text('Campo obbligatorio'), findsOneWidget);
    expect(find.text('È un numero, senza lettere'), findsOneWidget);
  });

  testWidgets('saves nothing when a check fails', (tester) async {
    final store = await pumpApp(tester, client: MockClient((_) async => http.Response('', 401)));

    await tester.enterText(_field('Chiave API FoxESS'), 'wrong-key');
    await _submit(tester);

    expect(find.textContaining('chiave API non valida'), findsOneWidget);
    expect(store.keys, isEmpty);
  });

  testWidgets('a good FoxESS key alone is enough', (tester) async {
    final store = await pumpApp(tester, client: _fox(['A1']));

    await tester.enterText(_field('Chiave API FoxESS'), ' good-key ');
    await _submit(tester);

    final saved = await SettingsStore(store).load();
    expect(saved?.foxEss?.apiKey, 'good-key');
    expect(saved?.foxEss?.serial, 'A1');
    expect(find.text('Oggi'), findsWidgets);
  });

  testWidgets('asks which inverter when there are several', (tester) async {
    final store = await pumpApp(tester, client: _fox(['A1', 'B2']));

    await tester.enterText(_field('Chiave API FoxESS'), 'good-key');
    await _submit(tester);
    await tester.tap(find.textContaining('B2').last);
    await tester.pumpAndSettle();

    expect((await SettingsStore(store).load())?.foxEss?.serial, 'B2');
  });

  testWidgets('the password is hidden until asked for', (tester) async {
    await pumpApp(tester);
    bool isHidden() => tester
        .widget<EditableText>(find.descendant(of: _field('Password SolarEdge'), matching: find.byType(EditableText)))
        .obscureText;

    expect(isHidden(), isTrue);
    await tester.tap(find.byTooltip('Mostra password'));
    await tester.pump();
    expect(isHidden(), isFalse);
  });

  testWidgets('sample data are always labelled, and lead back to the setup', (tester) async {
    final store = await pumpApp(tester);

    await tester.tap(find.text('Guarda con dati di esempio'));
    await tester.pumpAndSettle();
    for (final tab in ['Storico', 'Risparmio', 'Oggi']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Dati di esempio'), findsOneWidget, reason: tab);
    }

    await tester.tap(find.text('Collega'));
    await tester.pumpAndSettle();
    expect(find.text('Collega l\'impianto'), findsOneWidget);
    expect(store.keys, isNotEmpty);
  });

  testWidgets('deleting the data asks first and returns to the setup', (tester) async {
    final store = await pumpApp(tester, settings: bothAccounts);

    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancella tutti i dati'));
    await tester.pumpAndSettle();
    expect(store.keys, isNotEmpty);

    await tester.tap(find.text('Cancella'));
    await tester.pumpAndSettle();
    expect(store.keys, isEmpty);
    expect(find.text('Collega l\'impianto'), findsOneWidget);
  });

  testWidgets('says so when the phone cannot save the accounts', (tester) async {
    await pumpApp(tester, client: _fox(['A1']), secureStore: FailingStore()..failsToWrite = true);

    await tester.enterText(_field('Chiave API FoxESS'), 'good-key');
    await _submit(tester);

    expect(find.textContaining('memoria protetta'), findsOneWidget);
    expect(find.text('Collega l\'impianto'), findsOneWidget);
  });

  testWidgets('says so when the data cannot be deleted, and still clears the readings', (tester) async {
    final cache = InMemoryKeyValueStore();
    await cache.write('reading', '1');
    final store = FailingStore()..failsToClear = true;
    await pumpApp(tester, settings: bothAccounts, secureStore: store, cacheStore: cache);

    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancella tutti i dati'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancella'));
    await tester.pumpAndSettle();

    expect(find.textContaining('memoria protetta'), findsOneWidget);
    expect(cache.keys, isNot(contains('reading')));
  });

  testWidgets('saved secrets are never shown again, and stay when left empty', (tester) async {
    final store = await pumpApp(tester, settings: bothAccounts, client: _fox(['A1']));
    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collegamenti'));
    await tester.pumpAndSettle();

    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text('secret'), findsNothing);
    expect(find.textContaining('lascia vuoto'), findsNWidgets(2));

    // Without email and site SolarEdge is disconnected; the FoxESS key is kept.
    await tester.enterText(_field('Email SolarEdge'), '');
    await tester.enterText(_field('Site ID SolarEdge'), '');
    await _submit(tester);
    final saved = await SettingsStore(store).load();
    expect(saved?.solarEdge, isNull);
    expect(saved?.foxEss?.apiKey, 'key');
  });

  testWidgets('another account does not inherit the saved password', (tester) async {
    await pumpApp(tester, settings: bothAccounts);
    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collegamenti'));
    await tester.pumpAndSettle();

    await tester.enterText(_field('Email SolarEdge'), 'other@example.com');
    await _submit(tester);

    expect(find.text('Campo obbligatorio'), findsOneWidget);
  });

  testWidgets('changing inverter forgets the readings of the old one', (tester) async {
    final cache = InMemoryKeyValueStore();
    await cache.write('fox/SN1/day/2026-07-01', '1');
    await pumpApp(
      tester,
      settings: AppSettings(foxEss: bothAccounts.foxEss),
      client: _fox(['A1']),
      cacheStore: cache,
    );
    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collegamenti'));
    await tester.pumpAndSettle();
    await _submit(tester);

    expect(cache.keys.where((k) => k.contains('SN1')), isEmpty);
  });

  testWidgets('leaving during the check saves nothing', (tester) async {
    final answer = Completer<http.Response>();
    final store = await pumpApp(
      tester,
      settings: const AppSettings(isDemo: true),
      client: MockClient((_) => answer.future),
    );
    await tester.tap(find.text('Collega'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Chiave API FoxESS'), 'good-key');
    await tester.tap(find.text('Verifica e salva'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    answer.complete(_foxDevices(['A1', 'B2']));
    await tester.pumpAndSettle();

    expect((await SettingsStore(store).load())?.isDemo, isTrue);
  });

  testWidgets('sample numbers disappear as soon as a real plant is connected', (tester) async {
    final report = Completer<http.Response>();
    await pumpApp(
      tester,
      settings: const AppSettings(isDemo: true),
      client: MockClient((r) async => r.url.path == '/op/v0/device/list' ? _foxDevices(['A1']) : await report.future),
    );
    expect(find.textContaining('kWh'), findsWidgets);

    await tester.tap(find.text('Collega'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Chiave API FoxESS'), 'good-key');
    await tester.tap(find.text('Verifica e salva'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.textContaining('Dati di esempio'), findsNothing);
    expect(find.textContaining('kWh'), findsNothing);
    report.complete(http.Response('', 500));
    await tester.pumpAndSettle();
  });

  Future<void> openAccounts(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collegamenti'));
    await tester.pumpAndSettle();
  }

  testWidgets('FoxESS can be disconnected alone, after asking', (tester) async {
    final cache = InMemoryKeyValueStore();
    await cache.write('fox/SN1/day/2026-07-01', '1');
    await cache.write('solar/12/day/2026-06-01', '1');
    final store = await pumpApp(
      tester,
      settings: bothAccounts.withPrices(PriceList.single(const EnergyPrices(buy: 0.3, sell: 0.1))),
      cacheStore: cache,
    );
    await openAccounts(tester);

    await tester.tap(find.text('Scollega FoxESS'));
    await tester.pumpAndSettle();
    expect((await SettingsStore(store).load())?.foxEss, isNotNull, reason: 'it must ask first');
    await tester.tap(find.text('Scollega'));
    await tester.pumpAndSettle();

    final saved = await SettingsStore(store).load();
    expect(saved?.foxEss, isNull);
    expect(saved?.solarEdge?.password, 'secret');
    expect(saved?.prices, isNotNull);
    expect(cache.keys.where((k) => k.contains('SN1')), isEmpty);
    expect(cache.keys, contains('solar/12/day/2026-06-01'), reason: 'it may no longer be readable');
    expect(find.text('Oggi'), findsOneWidget);
  });

  testWidgets('SolarEdge can be disconnected alone too', (tester) async {
    final store = await pumpApp(tester, settings: bothAccounts);
    await openAccounts(tester);

    await tester.tap(find.text('Scollega SolarEdge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scollega'));
    await tester.pumpAndSettle();

    final saved = await SettingsStore(store).load();
    expect(saved?.solarEdge, isNull);
    expect(saved?.foxEss?.apiKey, 'key');
  });

  testWidgets('a disconnection that could not be saved keeps the memory of a refused password', (tester) async {
    final store = _SettingsLockedStore();
    await pumpApp(tester, settings: bothAccounts, secureStore: store);
    await RejectedLoginStore(store, bothAccounts.solarEdge!).remember();
    await openAccounts(tester);
    store.isLocked = true;

    await tester.tap(find.text('Scollega SolarEdge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scollega'));
    await tester.pumpAndSettle();

    expect((await SettingsStore(store).load())?.solarEdge, isNotNull);
    expect(await RejectedLoginStore(store, bothAccounts.solarEdge!).isRejected(), isTrue);
    expect(find.textContaining('memoria protetta'), findsOneWidget);
  });

  testWidgets('disconnecting FoxESS keeps the memory of a refused SolarEdge password', (tester) async {
    final store = await pumpApp(tester, settings: bothAccounts);
    await RejectedLoginStore(store, bothAccounts.solarEdge!).remember();
    await openAccounts(tester);

    await tester.tap(find.text('Scollega FoxESS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scollega'));
    await tester.pumpAndSettle();

    expect(await RejectedLoginStore(store, bothAccounts.solarEdge!).isRejected(), isTrue);
  });

  testWidgets('the only service cannot be disconnected: that is erasing everything', (tester) async {
    await pumpApp(tester, settings: AppSettings(foxEss: bothAccounts.foxEss));
    await openAccounts(tester);

    expect(find.textContaining('Scollega'), findsNothing);
  });
}
