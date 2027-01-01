import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/plant_repository.dart';
import '../../providers.dart';
import '../../shared/energy_colors.dart';
import '../../shared/format.dart';
import '../../shared/section_card.dart';
import '../../shared/stat_tile.dart';
import 'live_age.dart';
import 'live_summary.dart';

/// What the plant is doing now. Values too old to be "now" are left out.
class LiveCard extends ConsumerWidget {
  const LiveCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = EnergyColors.of(context);
    final live = ref.watch(liveProvider);
    final now = ref.watch(clockProvider)();
    final capacityReading = ref.watch(batteryCapacityProvider);
    final capacity = capacityReading.isReloading ? null : capacityReading.value;
    // While the plant changes the old values belong to another one.
    final reading = live.isReloading ? null : live.value;
    final flow = liveFlowOf(reading, now);
    final sentence = describeLive(flow);
    final level = flow.batteryLevel;
    final gridPower = switch ((flow.gridImport, flow.gridExport)) {
      (final bought?, final sold?) => max(bought, sold),
      _ => null,
    };
    return SectionCard(
      title: 'In questo momento',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sentence != null) ...[
            Text(sentence, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 18),
          ],
          TileGrid(
            tiles: [
              StatTile(
                label: 'Pannelli',
                value: formatKw(flow.production),
                icon: Icons.wb_sunny_outlined,
                color: colors.sun,
              ),
              StatTile(label: 'Casa', value: formatKw(flow.home), icon: Icons.home_outlined, color: colors.home),
              StatTile(
                label: 'Batteria',
                value: formatPercent(level == null ? null : level / 100),
                icon: Icons.battery_charging_full,
                color: colors.battery,
                note: [
                  describeCharge(level: level, capacity: capacity?.value),
                  describeBattery(flow),
                ].nonNulls.join('\n'),
              ),
              StatTile(
                label: 'Rete',
                value: formatKw(gridPower),
                icon: Icons.electrical_services,
                color: colors.grid,
                note: describeGrid(flow),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final problem in [
            ...liveProblems(reading, now),
            // When the live values fail too, FoxESS has already been named.
            if (capacity?.error != null && capacity?.value == null && reading?.fox.error == null)
              'Capacità della batteria non disponibile.',
          ]) ...[
            Text(problem, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 8),
          ],
          Text(
            '${_readAt(reading)}Valori indicativi: i due servizi si aggiornano in momenti diversi.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  static String _readAt(LiveReading? reading) => switch (reading?.solar.savedAt ?? reading?.fox.savedAt) {
        final time? => 'Letto alle ${formatTime(time)}. ',
        null => '',
      };
}
