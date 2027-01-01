import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/core/energy/period_energy.dart';

import 'plant_repository_test.dart' show FakeFox, FakeSolar;

/// One service answers and the other does not: its saved copy may hold a day, or an hour,
/// that was still going on. Joined with the full one, it would invent consumption.
void main() {
  late FakeSolar solar;
  late FakeFox fox;
  late DateTime now;
  late CloudPlantRepository repository;
  final month = Period.month(DateTime(2026, 7));

  setUp(() {
    solar = FakeSolar();
    fox = FakeFox();
    now = DateTime(2026, 7, 10, 8);
    repository = CloudPlantRepository(
      solar: solar,
      solarId: '1',
      battery: fox,
      batteryId: 'SN1',
      store: InMemoryKeyValueStore(),
      now: () => now,
    );
  });

  Future<PeriodEnergy> read(Period period) async {
    final reading = await repository.period(period);
    return PeriodEnergy.merge(
      period,
      solar: reading.solar.value,
      fox: reading.fox.value,
      total: reading.total,
      now: now,
    );
  }

  EnergyBucket bucketOf(PeriodEnergy energy, DateTime start) =>
      energy.buckets.firstWhere((b) => b.start == start);

  for (final period in [month, Period.week(DateTime(2026, 7, 10))]) {
    test('a day half saved by FoxESS is unknown in a ${period.kind.name}', () async {
      await read(period);
      now = DateTime(2026, 7, 15, 12);
      fox.failing = {month};

      final energy = await read(period);

      expect(bucketOf(energy, DateTime(2026, 7, 9)).slot, isNotNull);
      expect(bucketOf(energy, DateTime(2026, 7, 10)).slot, isNull);
      expect(bucketOf(energy, DateTime(2026, 7, 10)).production, 1, reason: 'SolarEdge did answer');
    });
  }

  test('a day half saved by SolarEdge is unknown too', () async {
    await read(month);
    now = DateTime(2026, 7, 15, 12);
    solar.failing = {month};

    final energy = await read(month);

    expect(bucketOf(energy, DateTime(2026, 7, 9)).slot, isNotNull);
    expect(bucketOf(energy, DateTime(2026, 7, 10)).slot, isNull);
  });

  test('the month half saved is left out of the year', () async {
    final year = Period.year(DateTime(2026));
    await read(year);
    now = DateTime(2026, 9, 2);
    fox.failing = {year};

    final energy = await read(year);

    expect(bucketOf(energy, DateTime(2026, 6)).slot, isNotNull);
    expect(bucketOf(energy, DateTime(2026, 7)).slot, isNull);
  });

  test('the hour half saved is left out of the day', () async {
    final day = Period.day(DateTime(2026, 7, 10));
    now = DateTime(2026, 7, 10, 10, 20);
    await read(day);
    now = DateTime(2026, 7, 10, 12, 30);
    fox.failing = {day};

    final energy = await read(day);

    expect(bucketOf(energy, DateTime(2026, 7, 10, 9)).slot, isNotNull);
    expect(bucketOf(energy, DateTime(2026, 7, 10, 10)).slot, isNull);
  });

  test('two copies of the same moment agree, and keep the day that was going on', () async {
    await read(month);
    now = DateTime(2026, 7, 10, 20);
    solar.failing = {month};
    fox.failing = {month};

    final energy = await read(month);

    expect(bucketOf(energy, DateTime(2026, 7, 10)).slot, isNotNull);
  });
}
