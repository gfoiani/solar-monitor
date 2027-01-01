import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/demo_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';

import '../../fixtures.dart';

const _offline = NetworkApiException(ApiService.solarEdge);

class FakeSolar implements SolarSource {
  Object? failure;
  double? value = 1;
  Set<int> unknown = const {};
  Future<void>? delay;
  int calls = 0;

  @override
  Future<List<SiteEnergyReading>> energy(Period period) async {
    calls++;
    if (failure case final failure?) throw failure;
    await delay;
    return [
      for (final (i, b) in period.buckets.indexed)
        SiteEnergyReading(start: b, production: unknown.contains(i) ? null : value),
    ];
  }

  @override
  Future<double?> livePower() async => failure == null ? 1.5 : throw failure!;
}

class FakeFox implements BatterySource {
  int calls = 0;
  Set<int> unknown = const {};
  DateTime? liveTime;

  @override
  Future<FoxReport> report(Period period) async {
    calls++;
    return foxReport(length: period.length, gridImport: 0.5, unknown: unknown);
  }

  @override
  Future<FoxLive> live() async => FoxLive(batteryLevel: 50, time: liveTime);
}

void main() {
  late FakeSolar solar;
  late FakeFox fox;
  late InMemoryKeyValueStore store;
  late DateTime now;
  final day = Period.day(DateTime(2026, 7, 1));

  CloudPlantRepository repository({String solarId = '1', bool withFox = true}) => CloudPlantRepository(
        solar: solar,
        solarId: solarId,
        battery: withFox ? fox : null,
        batteryId: 'SN1',
        store: store,
        now: () => now,
      );

  setUp(() {
    solar = FakeSolar();
    fox = FakeFox();
    store = InMemoryKeyValueStore();
    now = DateTime(2026, 7, 1, 15);
  });

  test('reads both services', () async {
    final reading = await repository().period(day);

    expect(reading.solar.value, hasLength(24));
    expect(reading.fox.value?.gridImport.first, 0.5);
    expect(reading.solar.savedAt, now);
    expect(reading.solar.error, isNull);
  });

  test('one failing service does not hide the other', () async {
    solar.failure = _offline;

    final reading = await repository().period(day);

    expect(reading.solar.value, isNull);
    expect(reading.solar.error, _offline);
    expect(reading.fox.value, isNotNull);
  });

  test('falls back to the saved reading and says that it is old', () async {
    await repository().period(day);
    final firstRead = now;
    now = now.add(const Duration(hours: 1));
    solar.failure = _offline;

    final reading = await repository().period(day);

    expect(reading.solar.value?.first.production, 1);
    expect(reading.solar.savedAt, firstRead);
    expect(reading.solar.error, _offline);
  });

  test('does not ask again within two minutes', () async {
    await repository().period(day);
    now = now.add(const Duration(minutes: 1));
    await repository().period(day);
    expect(solar.calls, 1);

    now = now.add(const Duration(minutes: 2));
    await repository().period(day);
    expect(solar.calls, 2);
  });

  test('a period saved a day after its end is never read again', () async {
    now = DateTime(2026, 7, 3, 1);
    await repository().period(day);
    now = DateTime(2026, 9);
    await repository().period(day);

    expect(solar.calls, 1);
    expect(fox.calls, 1);
  });

  test('a period saved before its end is read again', () async {
    await repository().period(day);
    now = DateTime(2026, 9);
    await repository().period(day);

    expect(solar.calls, 2);
  });

  test('does not save an answer without data', () async {
    now = DateTime(2026, 9);
    solar.value = null;
    await repository().period(day);
    await repository().period(day);

    expect(solar.calls, 2);
  });

  test('keeps different plants apart', () async {
    await repository().period(day);
    await repository(solarId: '2').period(day);

    expect(solar.calls, 2);
    expect(fox.calls, 1);
  });

  test('ignores a damaged saved reading', () async {
    await repository().period(day);
    for (final key in store.keys.toList()) {
      await store.write(key, '{"savedAt": 3');
    }

    expect((await repository().period(day)).solar.value, hasLength(24));
    expect(solar.calls, 2);
  });

  test('a service that is not configured is neither a value nor an error', () async {
    final reading = await repository(withFox: false).period(day);

    expect(reading.fox.value, isNull);
    expect(reading.fox.error, isNull);
  });

  test('reads the live values, one service at a time', () async {
    solar.failure = _offline;

    final live = await repository().live();

    expect(live.solar.error, _offline);
    expect(live.fox.value?.batteryLevel, 50);
  });

  test('sample data is complete and balanced for day, month and year', () async {
    final now = DateTime(2026, 7, 15, 15);
    final demo = DemoPlantRepository(now: () => now);

    for (final period in [Period.day(now), Period.month(now), Period.year(now)]) {
      final reading = await demo.period(period);
      final energy = PeriodEnergy.merge(period, solar: reading.solar.value, fox: reading.fox.value, now: now);

      expect(energy.gaps, isEmpty, reason: period.key);
      expect(energy.summary!.consumption, greaterThan(0));
      expect(energy.summary!.imbalance, closeTo(0, 1e-6));
    }
    expect((await demo.live()).fox.value?.batteryLevel, inInclusiveRange(0, 100));
  });

  test('the sample battery never gives back more than it got', () async {
    final now = DateTime(2027, 1, 1, 19);
    final demo = DemoPlantRepository(now: () => now);

    for (final month in [DateTime(2026, 7), DateTime(2026, 12)]) {
      final period = Period.month(month);
      final reading = await demo.period(period);
      final total = PeriodEnergy.merge(period, solar: reading.solar.value, fox: reading.fox.value, now: now).summary!;

      // What was left from the month before is at most one full battery.
      expect(total.batteryDischarge, lessThanOrEqualTo(total.batteryCharge + 10), reason: period.key);
    }
    expect((await demo.live()).solar.value, 0, reason: 'a January evening is dark');
  });

  test('a past period with holes is asked again, until it is complete', () async {
    now = DateTime(2026, 9);
    solar.unknown = {3};
    fox.unknown = {5};
    await repository().period(day);

    now = now.add(const Duration(hours: 1));
    solar.unknown = const {};
    fox.unknown = const {};
    await repository().period(day);
    now = now.add(const Duration(hours: 1));
    await repository().period(day);

    expect(solar.calls, 2);
    expect(fox.calls, 2);
  });

  test('an empty answer does not hide what was saved', () async {
    await repository().period(day);
    final firstRead = now;
    now = DateTime(2026, 9);
    solar.value = null;

    final reading = await repository().period(day);

    expect(reading.solar.value?.first.production, 1);
    expect(reading.solar.savedAt, firstRead);
    expect(reading.solar.error, isA<ResponseApiException>());
  });

  test('once closed, a late answer is not saved', () async {
    final answer = Completer<void>();
    solar.delay = answer.future;
    final closing = repository(withFox: false);

    final reading = closing.period(day);
    closing.close();
    answer.complete();
    await reading;

    expect(store.keys, isEmpty);
  });

  test('live values carry the time the inverter sent them', () async {
    fox.liveTime = DateTime(2026, 7, 1, 9);

    final live = await repository().live();

    expect(live.fox.savedAt, DateTime(2026, 7, 1, 9));
    expect(live.solar.savedAt, now);
  });
}
