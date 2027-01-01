import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../core/api/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/storage_guard.dart';

/// Forgets the account of one service and keeps the other.
class DisconnectButton extends ConsumerWidget {
  const DisconnectButton({super.key, required this.service, required this.isEnabled});

  final ApiService service;
  final bool isEnabled;

  String _consequence(AppLocalizations texts) => switch (service) {
    ApiService.solarEdge => texts.disconnectSolarEdgeBody,
    ApiService.foxEss => texts.disconnectFoxEssBody,
  };

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final texts = AppLocalizations.of(context);
    final actions = ref.read(accountActionsProvider);
    final isConfirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(texts.disconnectTitle(service.label)),
        content: Text(_consequence(texts)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(texts.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(texts.disconnect)),
        ],
      ),
    );
    if (isConfirmed != true || !context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await reportStorageFailure(context, () => actions.disconnect(service));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: isEnabled ? () => _confirm(context, ref) : null,
      icon: const Icon(Icons.link_off),
      label: Text(AppLocalizations.of(context).disconnectService(service.label)),
    ),
  );
}
