import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'core/api/fox_ess/fox_ess_client.dart';
import 'core/api/solar_edge/solar_edge_client.dart';
import 'core/data/app_settings.dart';
import 'core/data/cloud_plant_repository.dart';
import 'core/data/demo_plant_repository.dart';
import 'core/data/key_value_store.dart';
import 'core/data/plant_repository.dart';
import 'core/data/settings_store.dart';
import 'core/energy/period.dart';
import 'core/energy/savings.dart';
import 'features/setup/account_checker.dart';
import 'storage/platform_stores.dart';

const _liveRefresh = Duration(minutes: 2);
const _totalsRefresh = Duration(minutes: 15);

// ---- Infrastructure (override these in tests) ----------------------------------

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final secureStoreProvider = Provider<KeyValueStore>((ref) => const SecureKeyValueStore());
final cacheStoreProvider = Provider<KeyValueStore>((ref) => CacheKeyValueStore());
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final accountCheckerProvider = Provider<AccountChecker>(
  (ref) => AccountChecker(client: ref.watch(httpClientProvider), now: ref.watch(clockProvider)),
);

// ---- Settings --------------------------------------------------------------------

/// Null until the first setup.
final settingsProvider = AsyncNotifierProvider<SettingsNotifier, AppSettings?>(SettingsNotifier.new);

class SettingsNotifier extends AsyncNotifier<AppSettings?> {
  SettingsStore get _store => SettingsStore(ref.read(secureStoreProvider));

  @override
  Future<AppSettings?> build() => SettingsStore(ref.watch(secureStoreProvider)).load();

  Future<void> save(AppSettings settings) async {
    await _store.save(settings);
    state = AsyncData(settings);
  }

  Future<void> savePrices(EnergyPrices prices) async =>
      save((state.value ?? const AppSettings()).withPrices(prices));

  /// See `AccountActions.deleteEverything`, which also forgets the readings.
  Future<void> clear() async {
    await _store.clear();
    state = const AsyncData(null);
  }
}

// ---- Plant -------------------------------------------------------------------------

/// Rebuilt only when the accounts change, so that changing a price keeps the session.
final repositoryProvider = Provider<PlantRepository>((ref) {
  final (solarEdge, foxEss, isDemo) = ref.watch(
    settingsProvider.select((s) => (s.value?.solarEdge, s.value?.foxEss, s.value?.isDemo ?? false)),
  );
  final client = ref.watch(httpClientProvider);
  final now = ref.watch(clockProvider);
  if (isDemo) return DemoPlantRepository(now: now);

  final repository = CloudPlantRepository(
    solar: solarEdge == null
        ? null
        : SolarEdgeClient(
            email: solarEdge.email,
            password: solarEdge.password,
            siteId: solarEdge.siteId,
            client: client,
            now: now,
          ),
    solarId: solarEdge?.siteId ?? '',
    battery: foxEss == null
        ? null
        : FoxEssDevice(FoxEssClient(apiKey: foxEss.apiKey, client: client, now: now), foxEss.serial),
    batteryId: foxEss?.serial ?? '',
    store: ref.watch(cacheStoreProvider),
    now: now,
  );
  ref.onDispose(repository.close);
  return repository;
});

final liveProvider = FutureProvider.autoDispose<LiveReading>((ref) {
  _refreshEvery(ref, _liveRefresh);
  return ref.watch(repositoryProvider).live();
});

final periodProvider = FutureProvider.autoDispose.family<PeriodReading, Period>((ref, period) {
  if (period.isOngoing(ref.watch(clockProvider)())) _refreshEvery(ref, _totalsRefresh);
  return ref.watch(repositoryProvider).period(period);
});

/// Only while the app is in front: a phone in a pocket must not spend the daily quota.
void _refreshEvery(Ref ref, Duration interval) {
  final timer = Timer.periodic(interval, (_) {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
}

// ---- Selections that outlive a tab ---------------------------------------------------

final historyPeriodProvider = NotifierProvider<PeriodNotifier, Period>(
  () => PeriodNotifier((now) => Period.day(now).previous),
);
final savingsPeriodProvider = NotifierProvider<PeriodNotifier, Period>(() => PeriodNotifier(Period.month));

class PeriodNotifier extends Notifier<Period> {
  PeriodNotifier(this._initial);

  final Period Function(DateTime now) _initial;

  @override
  Period build() => _initial(ref.watch(clockProvider)());

  void select(Period period) => state = period;
}
