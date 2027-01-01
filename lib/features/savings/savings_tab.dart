import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
    final period = ref.watch(savingsPeriodProvider);
    final prices = ref.watch(settingsProvider.select((s) => s.value?.prices));
    if (prices == null) {
      return MessageView(
        icon: Icons.euro,
        message: 'Per calcolare il risparmio servono due prezzi, che trovi in bolletta: '
            'quanto paghi l\'energia e quanto ti pagano quella che vendi.',
        actionLabel: 'Imposta i prezzi',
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
              ...periodNotices(reading, energy, now),
              if (Savings.over(energy, prices) case final savings?)
                _SavingsCard(
                  savings: savings,
                  prices: {for (final bucket in energy.buckets) prices.at(bucket.start)},
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.savings, required this.prices});

  final Savings savings;

  /// Those that were valid at some time in the period.
  final Set<EnergyPrices> prices;

  String get _priceNote => prices.length == 1
      ? 'paghi ${formatPrice(prices.single.buy)} € e ti pagano ${formatPrice(prices.single.sell)} € al kWh'
      : 'ogni mese è calcolato con il prezzo che valeva allora';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasEarned = savings.actualCost < 0;
    return SectionCard(
      title: 'Hai risparmiato',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatEuro(savings.total),
              style: text.displayMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          _Line(label: 'Grazie ai pannelli', value: savings.fromPanels),
          _Line(label: 'Grazie alla batteria', value: savings.fromBattery),
          const Divider(height: 28),
          _Line(label: 'Senza impianto avresti speso', value: savings.costWithoutPlant),
          _Line(
            label: hasEarned ? 'Invece hai guadagnato' : 'Invece hai speso',
            value: savings.actualCost.abs(),
          ),
          const SizedBox(height: 12),
          Text(
            'È una stima sulla sola energia: $_priceNote. Non comprende le quote fisse della '
            'bolletta né il costo dell\'impianto.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            spacing: 12,
            children: [
              Expanded(child: Text(label)),
              Text(formatEuro(value), style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
}
