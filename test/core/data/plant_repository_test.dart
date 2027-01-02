import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/battery_plant.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_plant.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/demo_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';
import 'package:solar_monitor/core/energy/production_history.dart';

import '../../fixtures.dart';

const _offline = NetworkApiException(ApiService.solarEdge);

class FakeSolar implements SolarSource {
  Object? failure;
  double? value = 1;
  Set<int> unknown = const {};
  Future<void>? delay;
  int calls = 0;
  final List<Period> asked = [];
  Set<Period> failing = const {};
  bool withoutTotals = false;

  /// A day is read together with its month, which has its own rules.
  int timesAsked(Period period) => asked.where((p) => p == period).length;

  @override
  Future<List<SiteEnergyReading>> energy(Period period) async {
    calls++;
    asked.add(period);
    if (failure case final failure?) throw failure;
    if (failing.contains(period)) throw _offline;
    await delay;
    return [
      for (final (i, b) in period.buckets.indexed)
        SiteEnergyReading(
          start: b,
          production: unknown.contains(i) || withoutTotals && period.kind == PeriodKind.month ? null : value,
        ),
    ];
  }

  @override
  Future<double?> livePower() async => failure == null ? 1.5 : throw failure!;

  int detailCalls = 0;
  SolarPlant plantAnswer = const SolarPlant(peakPowerKw: 5.25);
  List<PanelEnergy> panelsAnswer = const [PanelEnergy(name: '1.0.1', kwh: 30)];

  @override
  Future<SolarPlant> plant() async {
    detailCalls++;
    return failure == null ? plantAnswer : throw failure!;
  }

  @override
  Future<List<PanelEnergy>> panels(Period period) async {
    detailCalls++;
    return failure == null ? panelsAnswer : throw failure!;
  }

  @override
  Future<ProductionHistory> productionHistory() async {
    detailCalls++;
    return failure == null ? ProductionHistory(since: DateTime(2025), months: {DateTime(2025): 100}) : throw failure!;
  }
}

class FakeFox implements BatterySource {
  int calls = 0;
  Set<int> unknown = const {};
  final List<Period> asked = [];
  Set<Period> failing = const {};
  int timesAsked(Period period) => asked.where((p) => p == period).length;
  DateTime? liveTime;
  double? capacity = 10.4;
  ApiException? capacityFailure;
  int capacityCalls = 0;

  /// Imports a tenth of the month's number, to tell the months apart.
  @override
  Future<FoxReport> report(Period period) async {
    calls++;
    asked.add(period);
    if (failing.contains(period)) throw const NetworkApiException(ApiService.foxEss);
    final gridImport = period.kind == PeriodKind.month ? period.start.month / 10 : 0.5;
    return foxReport(length: period.length, gridImport: gridImport, unknown: unknown);
  }

  @override
  Future<double?> capacityKwh() async {
    capacityCalls++;
    return capacityFailure == null ? capacity : throw capacityFailure!;
  }

  @override
  Future<FoxLive> live() async => FoxLive(batteryLevel: 50, time: liveTime);

  @override
  Future<BatteryPlant> plant() async =>
      capacityFailure == null ? const BatteryPlant(cycles: 321) : throw capacityFailure!;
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
    expect(solar.timesAsked(day), 1);

    now = now.add(const Duration(minutes: 2));
    await repository().period(day);
    expect(solar.timesAsked(day), 2);
  });

  test('a period saved a day after its end is never read again', () async {
    now = DateTime(2026, 7, 3, 1);
    await repository().period(day);
    now = DateTime(2026, 9);
    await repository().period(day);

    expect(solar.timesAsked(day), 1);
    expect(fox.timesAsked(day), 1);
  });

  test('a period saved before its end is read again', () async {
    await repository().period(day);
    now = DateTime(2026, 9);
    await repository().period(day);

    expect(solar.timesAsked(day), 2);
  });

  test('does not save an answer without data', () async {
    now = DateTime(2026, 9);
    solar.value = null;
    await repository().period(day);
    await repository().period(day);

    expect(solar.timesAsked(day), 2);
  });

  test('keeps different plants apart', () async {
    await repository().period(day);
    await repository(solarId: '2').period(day);

    expect(solar.timesAsked(day), 2);
    expect(fox.timesAsked(day), 1);
  });

  test('ignores a damaged saved reading', () async {
    await repository().period(day);
    for (final key in store.keys.toList()) {
      await store.write(key, '{"savedAt": 3');
    }

    expect((await repository().period(day)).solar.value, hasLength(24));
    expect(solar.timesAsked(day), 2);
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

  test('sample data is complete and balanced for every kind of period', () async {
    final now = DateTime(2026, 7, 15, 15);
    final demo = DemoPlantRepository(now: () => now);

    for (final period in [for (final kind in PeriodKind.values) Period.of(kind, now)]) {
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

    expect(solar.timesAsked(day), 2);
    expect(fox.timesAsked(day), 2);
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

  group('a week', () {
    final week = Period.week(DateTime(2026, 7)); // 29 June to 5 July
    final june = Period.month(DateTime(2026, 6));
    final july = Period.month(DateTime(2026, 7));

    test('is put together from the days of the months it touches', () async {
      now = DateTime(2026, 9);

      final reading = await repository().period(week);

      expect(solar.asked, [june, july]);
      expect(reading.solar.value!.map((r) => r.start), week.buckets);
      expect(reading.fox.value!.gridImport, [0.6, 0.6, 0.7, 0.7, 0.7, 0.7, 0.7]);
    });

    test('moving within a month that is over costs no more calls', () async {
      now = DateTime(2026, 9);
      final plant = repository();
      await plant.period(Period.week(DateTime(2026, 7, 8)));
      now = now.add(const Duration(hours: 1));
      await plant.period(Period.week(DateTime(2026, 7, 15)));

      expect(solar.calls, 1);
      expect(fox.calls, 1);
    });

    test('does not ask for a month still to come', () async {
      now = DateTime(2026, 6, 30, 12);

      final reading = await repository().period(week);
      final energy = PeriodEnergy.merge(week, solar: reading.solar.value, fox: reading.fox.value, now: now);

      expect(solar.asked, [june]);
      expect(energy.buckets, hasLength(2));
      expect(energy.gaps, isEmpty);
    });

    test('with one month unreadable keeps the other and counts the missing days', () async {
      now = DateTime(2026, 9);
      solar.failing = {june};

      final reading = await repository().period(week);
      final energy = PeriodEnergy.merge(week, solar: reading.solar.value, fox: reading.fox.value, now: now);

      expect(reading.solar.error, _offline);
      expect(reading.solar.savedAt, isNull, reason: 'June was never saved: there is no date to show');
      expect(energy.production, 5);
      expect(energy.gaps, hasLength(2));
    });

    test('is as old as its oldest part', () async {
      now = DateTime(2026, 7, 1, 8);
      await repository().period(june);
      final firstRead = now;
      now = now.add(const Duration(hours: 1));
      solar.failing = {june};

      expect((await repository().period(week)).solar.savedAt, firstRead);
    });

    test('without FoxESS has no FoxESS value or error', () async {
      final reading = await repository(withFox: false).period(week);

      expect(reading.fox.value, isNull);
      expect(reading.fox.savedAt, isNull);
      expect(reading.fox.error, isNull);
    });
  });

  group('battery capacity', () {
    test('is asked once a day', () async {
      expect((await repository().batteryCapacity()).value, 10.4);
      now = now.add(const Duration(hours: 20));
      expect((await repository().batteryCapacity()).value, 10.4);
      expect(fox.capacityCalls, 1);

      now = now.add(const Duration(hours: 5));
      await repository().batteryCapacity();
      expect(fox.capacityCalls, 2);
    });

    test('falls back to the saved one', () async {
      await repository().batteryCapacity();
      now = now.add(const Duration(days: 2));
      fox.capacityFailure = const NetworkApiException(ApiService.foxEss);

      final reading = await repository().batteryCapacity();

      expect(reading.value, 10.4);
      expect(reading.error, isA<NetworkApiException>());
    });

    test('is unknown when FoxESS does not report it or is not set up', () async {
      fox.capacity = null;

      expect((await repository().batteryCapacity()).value, isNull);
      expect((await repository(withFox: false).batteryCapacity()).value, isNull);
      expect(store.keys, isEmpty);
    });

    test('ignores a damaged saved value', () async {
      await repository().batteryCapacity();
      await store.write(store.keys.single, '{"savedAt": "${now.toIso8601String()}", "data": []}');

      expect((await repository().batteryCapacity()).value, 10.4);
    });
  });

  test('a day takes its totals from the month', () async {
    now = DateTime(2026, 9);

    final total = (await repository().period(day)).total!;

    expect(total.production, 1);
    expect(total.slot!.gridImport, 0.7, reason: 'what the July report says');
  });

  test('a day whose month cannot be read has no FoxESS totals', () async {
    now = DateTime(2026, 9);
    fox.failing = {Period.month(day.start)};

    final reading = await repository().period(day);

    expect(reading.total?.slot, isNull);
    expect(reading.fox.value, isNotNull);
  });

  test('a month saved after the day ended still gives its totals', () async {
    now = DateTime(2026, 7, 2, 9);
    await repository().period(day);
    now = now.add(const Duration(hours: 1));
    solar.failure = _offline;
    fox.failing = {Period.month(day.start)};

    final total = (await repository().period(day)).total;

    expect(total?.production, 1);
    expect(total?.slot?.gridImport, 0.7);
  });

  test('a day without a monthly production uses its hours, if all are known', () async {
    now = DateTime(2026, 9);
    solar.withoutTotals = true;
    expect((await repository().period(day)).total?.slot?.production, 24);

    solar.unknown = {3};
    store = InMemoryKeyValueStore();
    expect((await repository().period(day)).total?.slot, isNull);
  });

  test('a month saved during the day does not overrule the hours', () async {
    await repository().period(Period.month(day.start));
    now = now.add(const Duration(hours: 1));
    fox.failing = {Period.month(day.start)};

    expect((await repository().period(day)).total?.slot, isNull);
  });

  group('a complete period that ended lately', () {
    setUp(() => now = DateTime(2026, 7, 3, 1));

    test('is read again once a day, in case the service corrected it', () async {
      await repository().period(day);
      now = now.add(const Duration(hours: 5));
      await repository().period(day);
      expect(solar.timesAsked(day), 1);

      now = now.add(const Duration(days: 1));
      solar.value = 2;
      expect((await repository().period(day)).solar.value!.first.production, 2);
      expect(solar.timesAsked(day), 2);
    });

    test('keeps its copy, without alarms, when the service does not answer', () async {
      await repository().period(day);
      now = now.add(const Duration(days: 2));
      solar.failure = _offline;

      final reading = await repository().period(day);

      expect(reading.solar.value!.first.production, 1);
      expect(reading.solar.error, isNull);
    });

    test('a check that failed is not repeated before the next day', () async {
      await repository().period(day);
      now = now.add(const Duration(days: 2));
      solar.failure = _offline;
      await repository().period(day);
      now = now.add(const Duration(hours: 1));
      await repository().period(day);
      expect(solar.timesAsked(day), 2);

      now = now.add(const Duration(days: 1));
      solar
        ..failure = null
        ..value = 2;
      expect((await repository().period(day)).solar.value!.first.production, 2);
    });

    test('nor is one answered with holes', () async {
      await repository().period(day);
      now = now.add(const Duration(days: 2));
      solar.unknown = {12};
      await repository().period(day);
      now = now.add(const Duration(hours: 1));
      await repository().period(day);

      expect(solar.timesAsked(day), 2);
    });

    test('is not replaced by an answer with holes', () async {
      await repository().period(day);
      now = now.add(const Duration(days: 2));
      solar.unknown = {12};
      await repository().period(day);
      solar.failure = _offline;

      expect((await repository().period(day)).solar.value![12].production, 1);
    });
  });
}
