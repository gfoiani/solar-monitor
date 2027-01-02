import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/settings_store.dart';
import 'package:solar_monitor/core/energy/currency.dart';
import 'package:solar_monitor/core/energy/prices.dart';

void main() {
  final settings = AppSettings(
    solarEdge: const SolarEdgeAccount(email: 'me@example.com', password: 'p"ss', siteId: '12'),
    foxEss: const FoxEssAccount(apiKey: 'k', serial: 'SN1'),
    prices: PriceList.single(const EnergyPrices(buy: 0.3, sell: 0))
        .withEntry(PriceEntry(from: DateTime(2027, 2), prices: const EnergyPrices(buy: 0.4, sell: 0.1))),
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
    expect(loaded?.prices?.at(DateTime(2027, 1, 31)).buy, 0.3);
    expect(loaded?.prices?.at(DateTime(2027, 2)).buy, 0.4);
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

  test('an update keeps accounts and prices saved by version 0.1.2', () async {
    final kv = InMemoryKeyValueStore();
    // Written out on purpose: the key and the names must never change without a migration.
    await kv.write(
      'settings.v1',
      '{"solarEdge":{"email":"me@example.com","password":"secret","siteId":"12"},'
          '"foxEss":{"apiKey":"key","serial":"SN1"},'
          '"prices":[{"from":"2026-01-01","buy":0.27,"sell":0.12}],"isDemo":false}',
    );

    final loaded = await SettingsStore(kv).load();

    expect(loaded?.solarEdge?.email, 'me@example.com');
    expect(loaded?.solarEdge?.password, 'secret');
    expect(loaded?.solarEdge?.siteId, '12');
    expect(loaded?.foxEss?.apiKey, 'key');
    expect(loaded?.foxEss?.serial, 'SN1');
    expect(loaded?.prices?.entries.single.prices.buy, 0.27);
    expect(loaded?.prices?.entries.single.prices.sell, 0.12);
  });

  test('reads the single price saved by earlier versions', () async {
    final kv = InMemoryKeyValueStore();
    await kv.write(SettingsStore.storageKey, '{"prices":{"buy":0.25,"sell":0.1},"isDemo":false}');

    final loaded = await SettingsStore(kv).load();

    expect(loaded?.prices?.at(DateTime(2021)).buy, 0.25);
    expect(loaded?.prices?.at(DateTime(2030)).sell, 0.1);
  });

  test('ignores a damaged price and keeps the good ones', () async {
    final kv = InMemoryKeyValueStore();
    await kv.write(
      SettingsStore.storageKey,
      '{"prices":[{"from":"x","buy":1,"sell":1},{"from":"2027-01-01","buy":0.25,"sell":0.1}]}',
    );

    expect((await SettingsStore(kv).load())?.prices?.entries.single.prices.buy, 0.25);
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

  test('keeps the currency, which is the euro until another is chosen', () async {
    final store = InMemoryKeyValueStore();
    await SettingsStore(store).save(const AppSettings(currency: Currency.chf));
    expect((await SettingsStore(store).load())?.currency, Currency.chf);

    for (final older in ['{"isDemo":false}', '{"currency":"XXX"}', '{"currency":7}']) {
      await store.write(SettingsStore.storageKey, older);
      expect((await SettingsStore(store).load())?.currency, Currency.eur, reason: older);
    }
  });
}
