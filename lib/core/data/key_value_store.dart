/// The phone refused to read or write. It never carries the cause, which could quote a
/// stored value.
final class StorageException implements Exception {
  const StorageException() : isBeyondRepair = false;

  /// Not even erasing works: only Android can still do it.
  const StorageException.beyondRepair() : isBeyondRepair = true;

  final bool isBeyondRepair;
}

/// Minimal async key/value contract, so that storage can be swapped in tests.
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);

  /// Removes everything this store holds.
  Future<void> clear();
}

/// Keeps the saved readings, which can be forgotten one service at a time.
abstract interface class ReadingStore implements KeyValueStore {
  Future<void> removeAll({required String prefix});
}

class InMemoryKeyValueStore implements ReadingStore {
  final Map<String, String> _values = {};

  Iterable<String> get keys => _values.keys;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> clear() async => _values.clear();

  @override
  Future<void> removeAll({required String prefix}) async => _values.removeWhere((key, _) => key.startsWith(prefix));
}
