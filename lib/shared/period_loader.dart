import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/data/plant_repository.dart';
import '../core/energy/period.dart';
import '../core/energy/period_energy.dart';
import '../l10n/app_localizations.dart';
import '../providers.dart';
import 'message_view.dart';

/// Reads one period and hands it over already merged.
class PeriodLoader extends ConsumerWidget {
  const PeriodLoader({super.key, required this.period, required this.builder});

  final Period period;
  final Widget Function(PeriodReading reading, PeriodEnergy energy, DateTime now) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return switch (ref.watch(periodProvider(period))) {
      // While the plant changes the old value belongs to another one.
      AsyncValue(value: final reading?, isReloading: false) => builder(
        reading,
        PeriodEnergy.merge(
          period,
          solar: reading.solar.value,
          fox: reading.fox.value,
          total: reading.total,
          now: now,
          readAt: reading.fox.savedAt,
        ),
        now,
      ),
      AsyncError() => MessageView(
        icon: Icons.error_outline,
        message: AppLocalizations.of(context).loadFailed,
        actionLabel: AppLocalizations.of(context).retry,
        onAction: () => ref.invalidate(periodProvider(period)),
      ),
      _ => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}
