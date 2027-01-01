import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../core/energy/prices.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../../shared/message_view.dart';
import '../../shared/storage_guard.dart';
import 'price_dialog.dart';

/// Asks for the price that covers every reading, until another one is added.
Future<void> addFirstPrice(BuildContext context, WidgetRef ref) async {
  final entry = await showPriceDialog(context, now: ref.read(clockProvider)());
  if (entry == null || !context.mounted) return;
  await _save(context, ref, PriceList.single(entry.prices));
}

Future<void> _save(BuildContext context, WidgetRef ref, PriceList? prices) =>
    reportStorageFailure(context, () => ref.read(settingsProvider.notifier).savePrices(prices));

/// Every price with the months it holds for, newest first.
class PricesScreen extends ConsumerWidget {
  const PricesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prices = ref.watch(settingsProvider.select((s) => s.value?.prices));
    return Scaffold(
      appBar: AppBar(title: const Text('Prezzi dell\'energia')),
      body: prices == null
          ? MessageView(
              icon: Icons.euro,
              message: 'Nessun prezzo impostato: il risparmio non può essere calcolato.',
              actionLabel: 'Imposta i prezzi',
              onAction: () => addFirstPrice(context, ref),
            )
          : ListView(
              // An explicit padding replaces the one that clears the navigation bar.
              padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Quando il prezzo cambia, aggiungine uno nuovo: i mesi passati restano calcolati '
                    'con il loro. L\'ultimo vale finché non ne aggiungi un altro.',
                  ),
                ),
                for (final entry in prices.entries.reversed)
                  _PriceTile(
                    entry: entry,
                    validity: _validity(prices, entry),
                    onEdit: () => _edit(context, ref, prices, entry),
                    onDelete: () => _delete(context, ref, prices, entry),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: FilledButton.icon(
                    onPressed: () => _add(context, ref, prices),
                    icon: const Icon(Icons.add),
                    label: const Text('Aggiungi un nuovo prezzo'),
                  ),
                ),
              ],
            ),
    );
  }

  static String _validity(PriceList prices, PriceEntry entry) {
    final isFirst = entry == prices.entries.first;
    final from = formatPeriod(Period.month(entry.from));
    final end = prices.endOf(entry);
    if (end == null) return isFirst ? 'Per tutti i dati' : 'Da $from';
    final last = Period.month(end).previous;
    if (isFirst) return 'Fino a ${formatPeriod(last)}';
    return last.start == entry.from ? 'Solo $from' : 'Da $from a ${formatPeriod(last)}';
  }

  static Future<void> _add(BuildContext context, WidgetRef ref, PriceList prices) async {
    final added = await showPriceDialog(context, now: ref.read(clockProvider)(), others: prices.entries);
    if (added == null || !context.mounted) return;
    await _save(context, ref, prices.withEntry(added));
  }

  static Future<void> _edit(BuildContext context, WidgetRef ref, PriceList prices, PriceEntry entry) async {
    final others = [for (final e in prices.entries) if (e != entry) e];
    final changed = await showPriceDialog(
      context,
      now: ref.read(clockProvider)(),
      initial: entry,
      others: others,
    );
    if (changed == null || !context.mounted) return;
    await _save(context, ref, PriceList.of([...others, changed]));
  }

  static Future<void> _delete(BuildContext context, WidgetRef ref, PriceList prices, PriceEntry entry) async {
    final heir = switch (prices.entries.length) {
      1 => 'Il risparmio non sarà più calcolato finché non ne imposti un altro.',
      _ when entry == prices.entries.first => 'I suoi mesi useranno il prezzo successivo.',
      _ => 'I suoi mesi useranno il prezzo precedente.',
    };
    final isConfirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminare questo prezzo?'),
        content: Text(heir),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Elimina')),
        ],
      ),
    );
    if (isConfirmed != true || !context.mounted) return;
    await _save(context, ref, prices.without(entry));
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.entry, required this.validity, required this.onEdit, required this.onDelete});

  final PriceEntry entry;
  final String validity;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(validity),
        subtitle: Text(
          'Paghi ${formatPrice(entry.prices.buy)} €, ti pagano ${formatPrice(entry.prices.sell)} € al kWh',
        ),
        onTap: onEdit,
        trailing: IconButton(tooltip: 'Elimina', icon: const Icon(Icons.delete_outline), onPressed: onDelete),
      );
}
