import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../core/api/api_exception.dart';
import '../../shared/storage_guard.dart';

/// Forgets the account of one service and keeps the other.
class DisconnectButton extends ConsumerWidget {
  const DisconnectButton({super.key, required this.service, required this.isEnabled});

  final ApiService service;
  final bool isEnabled;

  String get _consequence => switch (service) {
    ApiService.solarEdge => 'Senza la produzione dei pannelli, l\'app non può calcolare consumi e risparmio.',
    ApiService.foxEss => 'Senza i dati di batteria e rete, l\'app non può calcolare consumi e risparmio.',
  };

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(accountActionsProvider);
    final isConfirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Scollegare ${service.label}?'),
        content: Text(
          '$_consequence Da questo telefono spariscono le credenziali e i dati già letti di ${service.label}; '
          'i prezzi restano.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Scollega')),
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
      label: Text('Scollega ${service.label}'),
    ),
  );
}
