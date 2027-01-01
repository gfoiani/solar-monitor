import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
      throwsA(isA<StorageException>().having((e) => '$e', 'text', contains('impostazioni di Android'))),
    );
  });
}
