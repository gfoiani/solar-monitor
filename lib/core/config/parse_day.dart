/// Parses `YYYY-MM-DD`. Returns null for anything else, and for days that do not exist:
/// `DateTime` alone would turn 31 February into 3 March.
DateTime? parseDay(String text) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
  final day = DateTime.tryParse(text);
  return day != null && day.toIso8601String().startsWith(text) ? day : null;
}
