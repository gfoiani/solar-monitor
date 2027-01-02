import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/app.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/production_history.dart';
import 'package:solar_monitor/providers.dart';

/// Wednesday 15 July 2026, 15:20.
final testNow = DateTime(2026, 7, 15, 15, 20);

const bothAccounts = AppSettings(
  solarEdge: SolarEdgeAccount(email: 'me@example.com', password: 'secret', siteId: '12'),
  foxEss: FoxEssAccount(apiKey: 'key', serial: 'SN1'),
);

class FakePlantRepository implements PlantRepository {
  FakePlantRepository({
    required this.onPeriod,
    this.liveReading = _noLive,
    this.capacity = const SourceReading(),
    this.plantDetails = const PlantDetails(solar: SourceReading(), battery: SourceReading()),
    this.onPanels,
    this.history = const SourceReading(),
  });

  static const _noLive = LiveReading(solar: SourceReading(), fox: SourceReading());

  PeriodReading Function(Period period) onPeriod;
  LiveReading liveReading;
  SourceReading<double> capacity;
  PlantDetails plantDetails;
  SourceReading<List<PanelEnergy>> Function(Period period)? onPanels;
  SourceReading<ProductionHistory> history;
  final List<Period> asked = [];

  @override
  Future<PeriodReading> period(Period period) async {
    asked.add(period);
    return onPeriod(period);
  }

  @override
  Future<LiveReading> live() async => liveReading;

  @override
  Future<SourceReading<double>> batteryCapacity() async => capacity;

  @override
  Future<PlantDetails> details() async => plantDetails;

  @override
  Future<SourceReading<List<PanelEnergy>>> panels(Period period) async =>
      onPanels?.call(period) ?? const SourceReading();

  @override
  Future<SourceReading<ProductionHistory>> productionHistory() async => history;
}

/// A store that can be told to fail, as the Android Keystore sometimes does.
class FailingStore extends InMemoryKeyValueStore {
  bool failsToWrite = false;
  bool failsToClear = false;

  @override
  Future<void> write(String key, String value) =>
      failsToWrite ? throw const StorageException() : super.write(key, value);

  @override
  Future<void> clear() => failsToClear ? throw const StorageException() : super.clear();
}

/// Starts the whole app on in-memory storage. Returns the encrypted store's stand-in.
Future<InMemoryKeyValueStore> pumpApp(
  WidgetTester tester, {
  AppSettings? settings,
  PlantRepository? repository,
  http.Client? client,
  InMemoryKeyValueStore? secureStore,
  ReadingStore? cacheStore,
  KeyValueStore? preferenceStore,
  List<Locale> phoneLocales = const [Locale('it', 'IT')],
  DateTime Function()? now,
  Future<String> Function()? appVersion,
  double textScale = 1,
  Size size = const Size(400, 2400),
  bool settles = true,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..localesTestValue = phoneLocales;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final store = secureStore ?? InMemoryKeyValueStore();
  if (settings != null) await SettingsStore(store).save(settings);
  final overrides = <Override>[
    secureStoreProvider.overrideWithValue(store),
    cacheStoreProvider.overrideWithValue(cacheStore ?? InMemoryKeyValueStore()),
    preferenceStoreProvider.overrideWithValue(preferenceStore ?? InMemoryKeyValueStore()),
    clockProvider.overrideWithValue(now ?? () => testNow),
    httpClientProvider.overrideWithValue(client ?? MockClient((_) async => http.Response('', 500))),
    appVersionProvider.overrideWith((_) => appVersion?.call() ?? Future.value('0.0.0')),
    if (repository != null) repositoryProvider.overrideWithValue(repository),
  ];
  await tester.pumpWidget(ProviderScope(retry: (_, _) => null, overrides: overrides, child: const SolarMonitorApp()));
  // Something that never ends, like a progress circle, never settles.
  settles ? await tester.pumpAndSettle() : await tester.pump();
  if (!settles) await tester.pump();
  return store;
}

/// `pageBack` looks for the English tooltip, which the other languages translate.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButtonIcon).last);
  await tester.pumpAndSettle();
}

/// Also reaches what a long list has not built yet.
Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 100, scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
