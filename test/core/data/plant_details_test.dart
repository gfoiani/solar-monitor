import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_plant.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/demo_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/production_history.dart';

import 'plant_repository_test.dart' show FakeFox, FakeSolar;

const _offline = NetworkApiException(ApiService.solarEdge);

void main() {
  late FakeSolar solar;
  late FakeFox fox;
  late InMemoryKeyValueStore store;
  late DateTime now;

  CloudPlantRepository repository({bool withFox = true, bool withSolar = true}) => CloudPlantRepository(
    solar: withSolar ? solar : null,
    solarId: '1',
    battery: withFox ? fox : null,
    batteryId: 'SN1',
    store: store,
    now: () => now,
  );

  setUp(() {
    solar = FakeSolar();
    fox = FakeFox();
    store = InMemoryKeyValueStore();
    now = DateTime(2026, 7, 15, 12);
  });

  test('joins what the two services say about the plant', () async {
    final details = await repository().details();

    expect(details.solar.value?.peakPowerKw, 5.25);
    expect(details.battery.value?.cycles, 321);
    expect(details.solar.savedAt, now);
  });

  test('a service that is not connected says nothing', () async {
    final details = await repository(withFox: false).details();

    expect(details.battery.value, isNull);
    expect(details.battery.error, isNull);
    expect((await repository(withSolar: false).panels(Period.year(now))).value, isNull);
    expect((await repository(withSolar: false).productionHistory()).value, isNull);
  });

  test('falls back to the saved copy, and says from when', () async {
    final readAt = now;
    await repository().details();
    await repository().panels(Period.year(now));
    await repository().productionHistory();
    now = now.add(const Duration(days: 2));
    solar.failure = _offline;

    final details = await repository().details();
    final panels = await repository().panels(Period.year(now));
    final history = await repository().productionHistory();

    expect(details.solar.value?.peakPowerKw, 5.25);
    expect(panels.value?.single.kwh, 30);
    expect(history.value?.months, {DateTime(2025): 100});
    for (final reading in [details.solar, panels, history]) {
      expect(reading.error, _offline);
      expect(reading.savedAt, readAt);
    }
    expect(details.battery.error, isNull, reason: 'the other service answered');
  });

  test('what never changes survives an answer that leaves it out, the state does not', () async {
    solar.plantAnswer = SolarPlant(
      peakPowerKw: 5.25,
      installedOn: DateTime(2021, 5, 14),
      panelCount: 14,
      panelModel: 'Mono 400 W',
      inverters: const [(model: 'SE5000H', powerKw: 5)],
      co2SavedKg: 100,
      isOnline: true,
      alertCount: 0,
    );
    await repository().details();
    now = now.add(const Duration(hours: 1));
    solar.plantAnswer = const SolarPlant(peakPowerKw: 6);

    final shown = (await repository().details()).solar.value!;
    solar.failure = _offline;
    now = now.add(const Duration(hours: 1));
    final saved = (await repository().details()).solar.value!;

    for (final plant in [shown, saved]) {
      expect(plant.peakPowerKw, 6);
      expect(plant.installedOn, DateTime(2021, 5, 14));
      expect(plant.panelCount, 14);
      expect(plant.panelModel, 'Mono 400 W');
      expect(plant.inverters, [(model: 'SE5000H', powerKw: 5.0)]);
      expect(plant.isOnline, isNull, reason: 'it may have changed');
      expect(plant.alertCount, isNull);
      expect(plant.co2SavedKg, isNull, reason: 'it grows');
    }
  });

  test('panels without any energy do not replace a good copy', () async {
    final year = Period.year(now);
    await repository().panels(year);
    final readAt = now;

    for (final empty in const [
      [PanelEnergy(name: '1.0.1', kwh: null)],
      <PanelEnergy>[],
    ]) {
      now = now.add(const Duration(hours: 1));
      solar.panelsAnswer = empty;
      final reading = await repository().panels(year);

      expect(reading.value?.single.kwh, 30);
      expect(reading.savedAt, readAt);
      expect(reading.error, isA<ResponseApiException>());
    }
  });

  test('a plant that does not measure its panels is not an error', () async {
    solar.panelsAnswer = const [];
    final reading = await repository().panels(Period.year(now));

    expect(reading.value, isEmpty);
    expect(reading.error, isNull);
  });

  test('without a saved copy a failure leaves nothing', () async {
    solar.failure = _offline;

    final history = await repository().productionHistory();

    expect(history.value, isNull);
    expect(history.error, _offline);
  });

  test('is not asked again for a quarter of an hour', () async {
    await repository().details();
    now = now.add(const Duration(minutes: 14));
    await repository().details();
    expect(solar.detailCalls, 1);

    now = now.add(const Duration(minutes: 2));
    await repository().details();
    expect(solar.detailCalls, 2);
  });

  test('the panels of a period that is over are asked once a day', () async {
    final june = Period.month(DateTime(2026, 6));
    await repository().panels(june);
    now = now.add(const Duration(hours: 23));
    await repository().panels(june);
    expect(solar.detailCalls, 1);

    await repository().panels(Period.month(now));
    expect(solar.detailCalls, 2, reason: 'another period is another copy');
  });

  test('disconnecting a service forgets what it said about the plant', () async {
    await repository().details();
    await repository().panels(Period.year(now));
    await repository().productionHistory();

    await store.removeAll(prefix: CloudPlantRepository.keyPrefixOf(ApiService.solarEdge));
    expect(store.keys, everyElement(startsWith('fox')));
    await store.removeAll(prefix: CloudPlantRepository.keyPrefixOf(ApiService.foxEss));
    expect(store.keys, isEmpty);
  });

  test('once closed it saves nothing more', () async {
    final closed = repository();
    final answer = closed.details();
    closed.close();
    await answer;

    expect(store.keys, isEmpty);
  });

  group('the sample plant', () {
    final demo = DemoPlantRepository(now: () => DateTime(2026, 7, 15, 13));

    test('has a card of its own', () async {
      final details = await demo.details();

      expect(details.solar.value?.peakPowerKw, 5);
      expect(details.battery.value?.capacityKwh, (await demo.batteryCapacity()).value);
      expect((details.solar.value?.alertCount, details.battery.value?.faultCount), (0, 0));
    });

    test('has one weak panel, and panels that add up to the production', () async {
      final june = Period.month(DateTime(2026, 6));
      final panels = (await demo.panels(june)).value!;
      final produced = (await demo.period(june)).solar.value!.fold(0.0, (sum, r) => sum + r.production!);

      expect(panels.fold(0.0, (sum, p) => sum + p.kwh!), closeTo(produced, 0.01));
      expect(PanelComparison.of(panels)!.weakCount, 1);
    });

    test('compares the same years that its history shows', () async {
      final history = (await demo.productionHistory()).value!;
      final june = Period.month(DateTime(2026, 6));
      final shown = history.compare(june, DateTime(2026, 7, 15, 13)).last;
      final produced = (await demo.period(june)).solar.value!.fold(0.0, (sum, r) => sum + r.production!);

      expect(shown.kwh, closeTo(produced, 0.01));
      expect(shown.coverage, Coverage.whole);
    });
  });
}
