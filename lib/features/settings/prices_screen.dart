import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../core/energy/prices.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../../shared/message_view.dart';
import '../../shared/storage_guard.dart';
import 'price_dialog.dart';

/// Asks for the price that covers every reading, until another one is added.
Future<void> addFirstPrice(BuildContext context, WidgetRef ref) async {
  final entry = await showPriceDialog(context, now: ref.read(clockProvider)(), currency: ref.read(currencyProvider));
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
    final formats = Formats.of(context);
    final texts = formats.texts;
    final currency = ref.watch(currencyProvider);
    final prices = ref.watch(settingsProvider.select((s) => s.value?.prices));
    return Scaffold(
      appBar: AppBar(title: Text(texts.energyPrices)),
      body: prices == null
          ? MessageView(
              icon: Icons.payments_outlined,
              message: texts.noPrices,
              actionLabel: texts.setPrices,
              onAction: () => addFirstPrice(context, ref),
            )
          : ListView(
              // An explicit padding replaces the one that clears the navigation bar.
              padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(texts.pricesIntro)),
                for (final entry in prices.entries.reversed)
                  _PriceTile(
                    validity: _validity(prices, entry, formats),
                    summary: texts.priceSummary(
                      formats.priceIn(currency, entry.prices.buy),
                      formats.priceIn(currency, entry.prices.sell),
                    ),
                    onEdit: () => _edit(context, ref, prices, entry),
                    onDelete: () => _delete(context, ref, prices, entry),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: FilledButton.icon(
                    onPressed: () => _add(context, ref, prices),
                    icon: const Icon(Icons.add),
                    label: Text(texts.addPrice),
                  ),
                ),
              ],
            ),
    );
  }

  static String _validity(PriceList prices, PriceEntry entry, Formats formats) {
    final texts = formats.texts;
    final isFirst = entry == prices.entries.first;
    final from = formats.period(Period.month(entry.from));
    final end = prices.endOf(entry);
    if (end == null) return isFirst ? texts.pricesForAll : texts.pricesFrom(from);
    final last = Period.month(end).previous;
    if (isFirst) return texts.pricesUntil(formats.period(last));
    return last.start == entry.from ? texts.pricesOnly(from) : texts.pricesBetween(from, formats.period(last));
  }

  static Future<void> _add(BuildContext context, WidgetRef ref, PriceList prices) async {
    final added = await showPriceDialog(
      context,
      now: ref.read(clockProvider)(),
      currency: ref.read(currencyProvider),
      others: prices.entries,
    );
    if (added == null || !context.mounted) return;
    await _save(context, ref, prices.withEntry(added));
  }

  static Future<void> _edit(BuildContext context, WidgetRef ref, PriceList prices, PriceEntry entry) async {
    final others = [
      for (final e in prices.entries)
        if (e != entry) e,
    ];
    final changed = await showPriceDialog(
      context,
      now: ref.read(clockProvider)(),
      currency: ref.read(currencyProvider),
      initial: entry,
      others: others,
    );
    if (changed == null || !context.mounted) return;
    await _save(context, ref, PriceList.of([...others, changed]));
  }

  static Future<void> _delete(BuildContext context, WidgetRef ref, PriceList prices, PriceEntry entry) async {
    final texts = AppLocalizations.of(context);
    final heir = switch (prices.entries.length) {
      1 => texts.deleteOnlyPrice,
      _ when entry == prices.entries.first => texts.deleteFirstPrice,
      _ => texts.deleteOtherPrice,
    };
    final isConfirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(texts.deletePriceTitle),
        content: Text(heir),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(texts.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(texts.delete)),
        ],
      ),
    );
    if (isConfirmed != true || !context.mounted) return;
    await _save(context, ref, prices.without(entry));
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.validity, required this.summary, required this.onEdit, required this.onDelete});

  final String validity;
  final String summary;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(validity),
    subtitle: Text(summary),
    onTap: onEdit,
    trailing: IconButton(
      tooltip: AppLocalizations.of(context).delete,
      icon: const Icon(Icons.delete_outline),
      onPressed: onDelete,
    ),
  );
}
