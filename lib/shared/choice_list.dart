import 'package:material_ui/material_ui.dart';

/// A screen to pick one of a few options, with the current one marked.
class ChoiceScreen<T> extends StatelessWidget {
  const ChoiceScreen({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.note,
  });

  final String title;

  /// What the reader must know before choosing.
  final String? note;

  /// Each option with its name, in the order they are shown.
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RadioGroup<T>(
        groupValue: selected,
        // Null only for a radio that can be switched off, and these cannot.
        onChanged: (value) => onSelected(value as T),
        child: ListView(
          // An explicit padding replaces the one that clears the navigation bar.
          padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (note != null) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(note)),
            for (final MapEntry(key: value, value: name) in options.entries)
              RadioListTile<T>(value: value, title: Text(name)),
          ],
        ),
      ),
    );
  }
}
