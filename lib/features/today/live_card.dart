import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/plant_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/energy_colors.dart';
import '../../shared/format.dart';
import '../../shared/section_card.dart';
import '../../shared/stat_tile.dart';
import 'live_age.dart';
import 'live_badges.dart';
import 'live_summary.dart';

/// What the plant is doing now. Values too old to be "now" are left out.
class LiveCard extends ConsumerWidget {
  const LiveCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final now = ref.watch(clockProvider)();
    final capacity = ref.watch(batteryCapacityProvider);
    // While the plant changes the old values belong to another one.
    final reading = live.isReloading ? null : live.value;
    return SectionCard(
      title: AppLocalizations.of(context).liveTitle,
      child: reading == null && live.isLoading
          ? const _Loading()
          : _LiveValues(reading: reading, capacity: capacity.isReloading ? null : capacity.value, now: now),
    );
  }
}

/// Without it, values on their way would look like values nobody sent.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16,
    children: [
      const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
      Expanded(child: Text(AppLocalizations.of(context).liveLoading)),
    ],
  );
}

class _LiveValues extends StatelessWidget {
  const _LiveValues({required this.reading, required this.capacity, required this.now});

  final LiveReading? reading;
  final SourceReading<double>? capacity;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final colors = EnergyColors.of(context);
    final reading = this.reading;
    final capacity = this.capacity;
    final flow = liveFlowOf(reading, now);
    final sentence = describeLive(flow, texts);
    final level = flow.batteryLevel;
    final gridPower = switch ((flow.gridImport, flow.gridExport)) {
      (final bought?, final sold?) => max(bought, sold),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiveBadges(flow: flow),
        if (sentence != null) ...[
          Text(sentence, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 18),
        ],
        TileGrid(
          tiles: [
            StatTile(
              label: texts.panels,
              value: formats.kw(flow.production),
              icon: Icons.wb_sunny_outlined,
              color: colors.sun,
            ),
            StatTile(label: texts.home, value: formats.kw(flow.home), icon: Icons.home_outlined, color: colors.home),
            StatTile(
              label: texts.battery,
              value: formats.percent(level == null ? null : level / 100),
              icon: Icons.battery_charging_full,
              color: colors.battery,
              note: [
                describeCharge(level: level, capacity: capacity?.value, formats: formats),
                describeBattery(flow, texts),
              ].nonNulls.join('\n'),
            ),
            StatTile(
              label: texts.grid,
              value: formats.kw(gridPower),
              icon: Icons.electrical_services,
              color: colors.grid,
              note: describeGrid(flow, texts),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final problem in [
          ...liveProblems(reading, now, formats),
          // When the live values fail too, FoxESS has already been named.
          if (capacity?.error != null && capacity?.value == null && reading?.fox.error == null)
            texts.capacityUnavailable,
        ]) ...[Text(problem, style: TextStyle(color: Theme.of(context).colorScheme.error)), const SizedBox(height: 8)],
        Text(_note(reading, formats), style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  static String _note(LiveReading? reading, Formats formats) =>
      switch (reading?.solar.savedAt ?? reading?.fox.savedAt) {
        final time? => formats.texts.liveRoughReadAt(formats.time(time)),
        null => formats.texts.liveRough,
      };
}
