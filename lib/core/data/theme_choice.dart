/// The looks of the app that can be chosen instead of following the phone.
enum ThemeChoice {
  light('light'),
  dark('dark');

  const ThemeChoice(this.code);

  /// What is saved: it must not change, whatever the name of the value becomes.
  final String code;

  static ThemeChoice? ofCode(String? code) => values.where((t) => t.code == code).firstOrNull;
}
