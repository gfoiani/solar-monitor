import 'package:material_ui/material_ui.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              const SizedBox(height: 14),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// A line of text with an icon, for things the reader should know about the numbers.
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.message, this.isProblem = false});

  final String message;
  final bool isProblem;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = isProblem ? scheme.onErrorContainer : scheme.onSurfaceVariant;
    return Card(
      color: isProblem ? scheme.errorContainer : scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Icon(isProblem ? Icons.warning_amber_rounded : Icons.info_outline, color: foreground),
            Expanded(
              child: Text(message, style: TextStyle(color: foreground)),
            ),
          ],
        ),
      ),
    );
  }
}
