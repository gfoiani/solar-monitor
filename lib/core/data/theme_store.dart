import 'key_value_store.dart';
import 'theme_choice.dart';

/// Keeps the chosen theme. Apart from the settings, like the language: it is needed before
/// them, and is not one of the data to erase.
final class ThemeStore {
  const ThemeStore(this._store);

  static const storageKey = 'theme';

  final KeyValueStore _store;

  /// Null to follow the phone. A choice that cannot be read is no reason to stop the app.
  Future<ThemeChoice?> load() async {
    try {
      return ThemeChoice.ofCode(await _store.read(storageKey));
    } on StorageException {
      return null;
    }
  }

  Future<void> save(ThemeChoice? theme) => _store.write(storageKey, theme?.code ?? '');
}
