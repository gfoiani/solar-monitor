import 'package:material_ui/material_ui.dart';

/// A centered message with up to two actions. Scrolls when large text does not fit.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.otherLabel,
    this.onOther,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A second choice, less prominent.
  final String? otherLabel;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final otherLabel = this.otherLabel;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.onSurfaceVariant),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            if (label != null) FilledButton(onPressed: onAction, child: Text(label)),
            if (otherLabel != null) TextButton(onPressed: onOther, child: Text(otherLabel)),
          ],
        ),
      ),
    );
  }
}
