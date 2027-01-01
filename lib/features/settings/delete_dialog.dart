import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/storage_guard.dart';

/// Asks first, then forgets everything this phone knows.
Future<void> confirmAndDeleteEverything(BuildContext context, WidgetRef ref) async {
  final texts = AppLocalizations.of(context);
  final actions = ref.read(accountActionsProvider);
  final isConfirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(texts.deleteAllTitle),
      content: Text(texts.deleteAllBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(texts.cancel)),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(texts.deleteAllConfirm)),
      ],
    ),
  );
  if (isConfirmed != true || !context.mounted) return;
  Navigator.of(context).popUntil((route) => route.isFirst);
  await reportStorageFailure(context, actions.deleteEverything);
}
