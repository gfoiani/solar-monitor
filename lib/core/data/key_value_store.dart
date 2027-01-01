/// The phone refused to read or write. Shown to the user; never carries the cause, which
/// could quote a stored value.
final class StorageException implements Exception {
  const StorageException() : _advice = 'Riavvialo e riprova.';

  /// Not even erasing works: only Android can still do it.
  const StorageException.beyondRepair()
    : _advice = 'Apri le impostazioni di Android, poi App, Solar Monitor, Memoria, e cancella i dati.';

  final String _advice;

  @override
  String toString() => 'Il telefono non riesce a usare la sua memoria protetta. $_advice';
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
