import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/savings.dart';

void main() {
  const settings = AppSettings(
    solarEdge: SolarEdgeAccount(email: 'me@example.com', password: 'p"ss', siteId: '12'),
    foxEss: FoxEssAccount(apiKey: 'k', serial: 'SN1'),
    prices: EnergyPrices(buy: 0.3, sell: 0),
  );

  test('has nothing before the first save', () async {
    expect(await SettingsStore(InMemoryKeyValueStore()).load(), isNull);
  });

  test('gives back what it saved', () async {
    final store = SettingsStore(InMemoryKeyValueStore());

    await store.save(settings);
    final loaded = await store.load();

    expect(loaded?.solarEdge?.password, 'p"ss');
    expect(loaded?.foxEss?.serial, 'SN1');
    expect(loaded?.prices?.buy, 0.3);
    expect(loaded?.isDemo, isFalse);
  });

  test('keeps the parts that are not set empty', () async {
    final store = SettingsStore(InMemoryKeyValueStore());

    await store.save(const AppSettings(isDemo: true));
    final loaded = await store.load();

    expect(loaded?.isDemo, isTrue);
    expect(loaded?.solarEdge, isNull);
    expect(loaded?.foxEss, isNull);
    expect(loaded?.prices, isNull);
  });

  test('starts over when the saved data is damaged', () async {
    final kv = InMemoryKeyValueStore();
    await kv.write(SettingsStore.storageKey, 'not json');

    expect(await SettingsStore(kv).load(), isNull);
  });

  test('forgets everything on request', () async {
    final store = SettingsStore(InMemoryKeyValueStore());
    await store.save(settings);

    await store.clear();

    expect(await store.load(), isNull);
  });

  test('never shows secrets when printed', () {
    expect('$settings ${settings.solarEdge} ${settings.foxEss}', isNot(contains('p"ss')));
  });
}
