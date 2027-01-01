import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../shared/storage_guard.dart';

/// Asks first, then forgets everything this phone knows.
Future<void> confirmAndDeleteEverything(BuildContext context, WidgetRef ref) async {
  final actions = ref.read(accountActionsProvider);
  final isConfirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cancellare tutto?'),
      content: const Text(
        'Da questo telefono spariscono credenziali, prezzi e dati salvati. '
        'I tuoi account SolarEdge e FoxESS non cambiano.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Cancella')),
      ],
    ),
  );
  if (isConfirmed != true || !context.mounted) return;
  Navigator.of(context).popUntil((route) => route.isFirst);
  await reportStorageFailure(context, actions.deleteEverything);
}
