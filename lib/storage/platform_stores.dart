import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/data/key_value_store.dart';

/// Backed by the Android Keystore: this is where credentials go.
final class SecureKeyValueStore implements KeyValueStore {
  const SecureKeyValueStore();

  // Without this an unreadable entry would silently erase the credentials.
  static const _storage = FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: false));

  @override
  Future<String?> read(String key) => _guard(() => _storage.read(key: key));

  @override
  Future<void> write(String key, String value) => _guard(() => _storage.write(key: key, value: value));

  // For when the user asks to erase everything: then the unreadable key goes too. The plugin
  // opens the key even to delete, so without this an unreadable one could never be replaced.
  static const _resettingStorage = FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: true));

  @override
  Future<void> clear() async {
    try {
      await _guard(_storage.deleteAll);
    } on StorageException {
      await _guard(_resettingStorage.deleteAll, orElse: const StorageException.beyondRepair());
    }
  }
}

/// Plain storage for saved readings. Never for credentials.
final class CacheKeyValueStore implements ReadingStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _guard(() => _preferences.getString(key));

  @override
  Future<void> write(String key, String value) => _guard(() => _preferences.setString(key, value));

  @override
  Future<void> clear() => _guard(_preferences.clear);

  @override
  Future<void> removeAll({required String prefix}) => _guard(() async {
    final keys = (await _preferences.getKeys()).where((key) => key.startsWith(prefix)).toSet();
    // An empty list would mean every key.
    if (keys.isNotEmpty) await _preferences.clear(allowList: keys);
  });
}

Future<T> _guard<T>(Future<T> Function() action, {StorageException orElse = const StorageException()}) async {
  try {
    return await action();
  } on PlatformException {
    throw orElse;
  }
}
