import 'app_language.dart';
import 'key_value_store.dart';

/// Keeps the chosen language. Apart from the settings, because it is needed before the first
/// setup and when the settings cannot be read.
final class LanguageStore {
  const LanguageStore(this._store);

  static const storageKey = 'language';

  final KeyValueStore _store;

  /// Null to follow the phone. A choice that cannot be read is no reason to stop the app.
  Future<AppLanguage?> load() async {
    try {
      return AppLanguage.ofCode(await _store.read(storageKey));
    } on StorageException {
      return null;
    }
  }

  Future<void> save(AppLanguage? language) => _store.write(storageKey, language?.code ?? '');
}
