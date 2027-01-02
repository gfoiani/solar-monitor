import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../../shared/message_view.dart';
import '../../shared/reading_notices.dart';
import '../home/refreshable_list.dart';
import 'facts_cards.dart';
import 'panels_card.dart';
import 'status_card.dart';

/// What the plant is made of, whether it is well, and its panels one by one.
class PlantTab extends ConsumerWidget {
  const PlantTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    return switch (ref.watch(plantDetailsProvider)) {
      // While the plant changes the old value belongs to another one.
      AsyncValue(value: final details?, isReloading: false) => RefreshableList(
        onRefresh: () async {
          ref.invalidate(plantDetailsProvider);
          ref.invalidate(panelsProvider);
          await ref.read(plantDetailsProvider.future);
        },
        children: [
          ...sourceNotices(
            details.solar,
            formats,
            whenMissing: texts.detailsUnavailable,
            whenNotConnected: texts.detailsNoSolar,
          ),
          ...sourceNotices(
            details.battery,
            formats,
            whenMissing: texts.detailsUnavailable,
            whenNotConnected: texts.detailsNoFox,
          ),
          StatusCard(details: details),
          if (details.solar.value case final solar?) SolarCard(plant: solar),
          if (details.battery.value case final battery?) BatteryCard(plant: battery),
          const PanelsCard(),
        ],
      ),
      AsyncError() => MessageView(
        icon: Icons.error_outline,
        message: AppLocalizations.of(context).loadFailed,
        actionLabel: AppLocalizations.of(context).retry,
        onAction: () => ref.invalidate(plantDetailsProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
