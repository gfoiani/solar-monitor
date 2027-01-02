import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'core/api/fox_ess/fox_ess_client.dart';
import 'core/api/solar_edge/solar_edge_client.dart';
import 'core/data/account_checker.dart';
import 'core/data/app_language.dart';
import 'core/data/app_settings.dart';
import 'core/data/cloud_plant_repository.dart';
import 'core/data/demo_plant_repository.dart';
import 'core/data/key_value_store.dart';
import 'core/data/language_store.dart';
import 'core/data/plant_repository.dart';
import 'core/data/rejected_login_store.dart';
import 'core/data/settings_store.dart';
import 'core/data/theme_choice.dart';
import 'core/data/theme_store.dart';
import 'core/energy/currency.dart';
import 'core/energy/panel_comparison.dart';
import 'core/energy/period.dart';
import 'core/energy/prices.dart';
import 'core/energy/production_history.dart';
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
final cacheStoreProvider = Provider<ReadingStore>((ref) => CacheKeyValueStore());
final preferenceStoreProvider = Provider<KeyValueStore>((ref) => PreferenceKeyValueStore());
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// As written in the installed APK, so it always tells which release is running.
final appVersionProvider = FutureProvider<String>((ref) => installedVersion());

Future<String> installedVersion() async => (await PackageInfo.fromPlatform()).version;

final accountCheckerProvider = Provider<AccountChecker>(
  (ref) => AccountChecker(client: ref.watch(httpClientProvider), now: ref.watch(clockProvider)),
);

// ---- Language --------------------------------------------------------------------

/// Null to follow the phone.
final languageProvider = AsyncNotifierProvider<LanguageNotifier, AppLanguage?>(LanguageNotifier.new);

class LanguageNotifier extends AsyncNotifier<AppLanguage?> {
  @override
  Future<AppLanguage?> build() => LanguageStore(ref.watch(preferenceStoreProvider)).load();

  Future<void> choose(AppLanguage? language) async {
    await LanguageStore(ref.read(preferenceStoreProvider)).save(language);
    state = AsyncData(language);
  }
}

// ---- Theme -----------------------------------------------------------------------

/// Null to follow the phone.
final themeProvider = AsyncNotifierProvider<ThemeNotifier, ThemeChoice?>(ThemeNotifier.new);

class ThemeNotifier extends AsyncNotifier<ThemeChoice?> {
  @override
  Future<ThemeChoice?> build() => ThemeStore(ref.watch(preferenceStoreProvider)).load();

  Future<void> choose(ThemeChoice? theme) async {
    await ThemeStore(ref.read(preferenceStoreProvider)).save(theme);
    state = AsyncData(theme);
  }
}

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

  Future<void> savePrices(PriceList? prices) async => save((state.value ?? const AppSettings()).withPrices(prices));

  Future<void> saveCurrency(Currency currency) async =>
      save((state.value ?? const AppSettings()).withCurrency(currency));

  /// See `AccountActions.deleteEverything`, which also forgets the readings.
  Future<void> clear() async {
    await _store.clear();
    state = const AsyncData(null);
  }
}

/// What the prices are in.
final currencyProvider = Provider<Currency>(
  (ref) => ref.watch(settingsProvider.select((s) => s.value?.currency ?? Currency.eur)),
);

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
            rejectionMemory: RejectedLoginStore(ref.watch(secureStoreProvider), solarEdge),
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

/// Kept while the plant stays the same: it hardly ever changes.
final batteryCapacityProvider = FutureProvider<SourceReading<double>>(
  (ref) => ref.watch(repositoryProvider).batteryCapacity(),
);

final plantDetailsProvider = FutureProvider.autoDispose<PlantDetails>((ref) => ref.watch(repositoryProvider).details());

final panelsProvider = FutureProvider.autoDispose.family<SourceReading<List<PanelEnergy>>, Period>(
  (ref, period) => ref.watch(repositoryProvider).panels(period),
);

final productionHistoryProvider = FutureProvider.autoDispose<SourceReading<ProductionHistory>>(
  (ref) => ref.watch(repositoryProvider).productionHistory(),
);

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
  () => PeriodNotifier(PeriodKind.day, daysBehind: 1),
);
final savingsPeriodProvider = NotifierProvider<PeriodNotifier, Period>(() => PeriodNotifier(PeriodKind.month));

/// A month behind, so that the year or the month it opens on is never one just begun.
final panelsPeriodProvider = NotifierProvider<PeriodNotifier, Period>(
  () => PeriodNotifier(PeriodKind.year, daysBehind: 30),
);

/// The period on screen, and the [date] it was chosen for. Without the date, a month seen by
/// week and then by month again could become the month before.
class PeriodNotifier extends Notifier<Period> {
  PeriodNotifier(this._initialKind, {int daysBehind = 0}) : _startsBehind = daysBehind;

  final PeriodKind _initialKind;
  final int _startsBehind;
  late DateTime _date;

  /// How far behind today the date stays as time goes by. Null when a date was chosen.
  int? _daysBehind;

  DateTime get date => _date;

  @override
  Period build() {
    final now = ref.watch(clockProvider)();
    _daysBehind = _startsBehind;
    _date = _dateBehind(now, _startsBehind);
    return Period.of(_initialKind, _date);
  }

  static DateTime _dateBehind(DateTime now, int days) => DateTime(now.year, now.month, now.day - days);

  /// Time went by while the app was away: what was "this month" may now be the one before.
  void catchUp() {
    final daysBehind = _daysBehind;
    if (daysBehind == null) return;
    _date = _dateBehind(ref.read(clockProvider)(), daysBehind);
    state = Period.of(state.kind, _date);
  }

  /// Moves to [period]: its date becomes today if it is going on, otherwise its start.
  void select(Period period) {
    final now = ref.read(clockProvider)();
    final start = period.start.isBefore(firstDataDate) ? firstDataDate : period.start;
    _date = period.isOngoing(now) ? now : start;
    _daysBehind = period.isOngoing(now) ? 0 : null;
    state = period;
  }

  void changeKind(PeriodKind kind) => state = Period.of(kind, _date);

  /// Opens the period that holds [date].
  void goTo(DateTime date) {
    _date = date;
    _daysBehind = Period.day(date).isOngoing(ref.read(clockProvider)()) ? 0 : null;
    state = Period.of(state.kind, date);
  }
}
