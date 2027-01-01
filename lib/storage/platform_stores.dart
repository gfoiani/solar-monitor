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
  Future<void> write(String key, String value) =>
      _guard(() => _storage.write(key: key, value: value));

  @override
  Future<void> clear() => _guard(_storage.deleteAll);
}

/// Plain storage for saved readings. Never for credentials.
final class CacheKeyValueStore implements KeyValueStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _guard(() => _preferences.getString(key));

  @override
  Future<void> write(String key, String value) =>
      _guard(() => _preferences.setString(key, value));

  @override
  Future<void> clear() => _guard(_preferences.clear);
}

Future<T> _guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on PlatformException {
    throw const StorageException();
  }
}
