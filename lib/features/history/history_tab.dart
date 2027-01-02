import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../providers.dart';
import '../../shared/period_picker.dart';
import '../../shared/period_view.dart';
import '../home/refreshable_list.dart';
import 'years_card.dart';

class HistoryTab extends ConsumerWidget {
  const HistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(historyPeriodProvider);
    final notifier = ref.read(historyPeriodProvider.notifier);
    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(periodProvider(period));
        ref.invalidate(productionHistoryProvider);
        await ref.read(periodProvider(period).future);
      },
      children: [
        PeriodPicker(period: period, kinds: PeriodKind.values, notifier: notifier),
        PeriodView(period: period, onChanged: notifier.select),
        if (period.kind case PeriodKind.month || PeriodKind.year) YearsCard(period: period),
      ],
    );
  }
}
