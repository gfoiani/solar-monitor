import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/period_view.dart';
import '../home/refreshable_list.dart';
import 'live_card.dart';

class TodayTab extends ConsumerWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watching the live values rebuilds the tab, which also moves it on at midnight.
    ref.watch(liveProvider);
    final today = Period.day(ref.watch(clockProvider)());
    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(liveProvider);
        ref.invalidate(batteryCapacityProvider);
        ref.invalidate(periodProvider(today));
        await ref.read(periodProvider(today).future);
      },
      children: [
        const LiveCard(),
        PeriodView(period: today, title: AppLocalizations.of(context).todaySoFar),
      ],
    );
  }
}
