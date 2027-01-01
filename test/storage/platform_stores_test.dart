import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/storage/platform_stores.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <(String, String)>[];

  /// Plays an Android key that cannot be read any more: only a reset gets past it.
  void breakKey({bool canReset = true}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      final options = arguments['options']! as Map<Object?, Object?>;
      final resets = '${options['resetOnError']}';
      calls.add((call.method, resets));
      if (resets == 'true' && canReset) return null;
      throw PlatformException(code: 'Exception encountered');
    });
  }

  setUp(calls.clear);
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null),
  );

  test('reading never erases what it cannot read', () async {
    breakKey();

    await expectLater(const SecureKeyValueStore().read('k'), throwsA(isA<StorageException>()));

    expect(calls, [('read', 'false')]);
  });

  test('deleting everything works even when the key is unreadable', () async {
    breakKey();

    await const SecureKeyValueStore().clear();

    expect(calls, [('deleteAll', 'false'), ('deleteAll', 'true')]);
  });

  test('when nothing works it says what to do on the phone', () async {
    breakKey(canReset: false);

    await expectLater(
      const SecureKeyValueStore().clear(),
      throwsA(isA<StorageException>().having((e) => e.isBeyondRepair, 'isBeyondRepair', isTrue)),
    );
  });

  test('forgetting the readings keeps the preferences, and the other way round', () async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final readings = CacheKeyValueStore();
    final preferences = PreferenceKeyValueStore();
    await readings.write('solar/1', 'reading');
    await preferences.write('language', 'de');

    await readings.clear();
    expect(await readings.read('solar/1'), isNull);
    expect(await preferences.read('language'), 'de');

    await readings.write('solar/1', 'reading');
    await preferences.clear();
    expect(await preferences.read('language'), isNull);
    expect(await readings.read('solar/1'), 'reading');
  });
}
