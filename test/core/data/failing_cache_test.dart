import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/energy/period.dart';

import 'plant_repository_test.dart' show FakeFox, FakeSolar;

class _BrokenStore extends InMemoryKeyValueStore {
  @override
  Future<String?> read(String key) => throw const StorageException();
  @override
  Future<void> write(String key, String value) => throw const StorageException();
}

void main() {
  final now = DateTime(2026, 7, 10, 8);

  test('what the services sent is shown even if the phone cannot save it', () async {
    final repository = CloudPlantRepository(
      solar: FakeSolar(),
      solarId: '1',
      battery: FakeFox(),
      batteryId: 'SN1',
      store: _BrokenStore(),
      now: () => now,
    );

    final reading = await repository.period(Period.day(now));
    final capacity = await repository.batteryCapacity();

    expect(reading.solar.value, isNotEmpty);
    expect(reading.solar.error, isNull);
    expect(reading.fox.value, isNotNull);
    expect(capacity.value, 10.4);
  });
}
