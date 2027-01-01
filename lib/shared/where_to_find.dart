import 'package:material_ui/material_ui.dart';

/// Steps to find something the app asks for, closed until the [question] is tapped.
class WhereToFind extends StatelessWidget {
  const WhereToFind({super.key, required this.question, required this.steps});

  final String question;

  /// With an empty line between one step and the next.
  final String steps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExpansionTile(
      leading: Icon(Icons.help_outline, color: scheme.primary),
      title: Text(question),
      textColor: scheme.primary,
      collapsedTextColor: scheme.primary,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      shape: const Border(),
      children: [
        // The steps hold addresses to copy.
        SelectionArea(
          child: Column(
            spacing: 10,
            children: [for (final (index, step) in steps.split('\n\n').indexed) _Step(number: index + 1, text: step)],
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text('$number.', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
