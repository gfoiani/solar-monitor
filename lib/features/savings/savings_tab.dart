import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/currency.dart';
import '../../core/energy/inverter_use.dart';
import '../../core/energy/period.dart';
import '../../core/energy/prices.dart';
import '../../core/energy/savings.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../../shared/message_view.dart';
import '../../shared/period_loader.dart';
import '../../shared/period_picker.dart';
import '../../shared/reading_notices.dart';
import '../../shared/section_card.dart';
import '../home/refreshable_list.dart';
import '../settings/prices_screen.dart';

class SavingsTab extends ConsumerWidget {
  const SavingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final period = ref.watch(savingsPeriodProvider);
    final prices = ref.watch(settingsProvider.select((s) => s.value?.prices));
    if (prices == null) {
      return MessageView(
        icon: Icons.payments_outlined,
        message: texts.savingsNeedPrices,
        actionLabel: texts.setPrices,
        onAction: () => addFirstPrice(context, ref),
      );
    }
    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(periodProvider(period));
        await ref.read(periodProvider(period).future);
      },
      children: [
        PeriodPicker(
          period: period,
          kinds: const [PeriodKind.month, PeriodKind.year],
          notifier: ref.read(savingsPeriodProvider.notifier),
        ),
        PeriodLoader(
          period: period,
          builder: (reading, energy, now) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ...periodNotices(reading, energy, now, formats),
              if (Savings.over(energy, prices) case final savings?)
                _SavingsCard(
                  savings: savings,
                  prices: {for (final bucket in energy.buckets) prices.at(bucket.start)},
                  currency: ref.watch(currencyProvider),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.savings, required this.prices, required this.currency});

  final Savings savings;

  /// Those that were valid at some time in the period.
  final Set<EnergyPrices> prices;
  final Currency currency;

  String _note(Formats formats) => prices.length == 1
      ? formats.texts.savingsNoteOnePrice(
          formats.priceIn(currency, prices.single.buy),
          formats.priceIn(currency, prices.single.sell),
        )
      : formats.texts.savingsNoteManyPrices;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final text = Theme.of(context).textTheme;
    final hasEarned = savings.actualCost < 0;
    return SectionCard(
      title: texts.savedTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formats.money(savings.total, currency),
              style: text.displayMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          _Line(label: texts.savedByPanels, value: formats.money(savings.fromPanels, currency)),
          _Line(label: texts.savedByBattery, value: formats.money(savings.fromBattery, currency)),
          const Divider(height: 28),
          _Line(label: texts.costWithoutPlant, value: formats.money(savings.costWithoutPlant, currency)),
          _Line(
            label: hasEarned ? texts.earnedInstead : texts.spentInstead,
            value: formats.money(savings.actualCost.abs(), currency),
          ),
          const SizedBox(height: 12),
          Text(_note(formats), style: text.bodySmall),
          const SizedBox(height: 8),
          Text(texts.savingsNoteInverter(formats.kwh(inverterKwhPerDay)), style: text.bodySmall),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}
