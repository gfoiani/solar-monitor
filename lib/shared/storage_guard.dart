import 'package:material_ui/material_ui.dart';

import '../core/data/key_value_store.dart';
import '../l10n/app_localizations.dart';
import 'failure_texts.dart';

/// Runs [action] and tells the user when the phone's storage refuses it.
Future<void> reportStorageFailure(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final texts = AppLocalizations.of(context);
  try {
    await action();
  } on StorageException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeStorageFailure(e, texts))));
  }
}
