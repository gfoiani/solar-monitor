/// The languages with a translation in `lib/l10n`, each with the name its speakers give it.
/// [defaultRegion] sets how dates and numbers are written when the phone does not say.
enum AppLanguage {
  italian('it', 'Italiano', defaultRegion: 'IT'),
  english('en', 'English', defaultRegion: 'GB'),
  german('de', 'Deutsch', defaultRegion: 'DE'),
  french('fr', 'Français', defaultRegion: 'FR'),
  spanish('es', 'Español', defaultRegion: 'ES'),
  portuguese('pt', 'Português', defaultRegion: 'PT');

  const AppLanguage(this.code, this.nativeName, {required this.defaultRegion});

  final String code;
  final String nativeName;
  final String defaultRegion;

  static AppLanguage? ofCode(String? code) => values.where((l) => l.code == code).firstOrNull;
}
