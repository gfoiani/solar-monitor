import 'package:material_ui/material_ui.dart';

import '../../core/api/fox_ess/battery_plant.dart';
import '../../core/api/solar_edge/solar_plant.dart';
import '../../core/data/plant_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/energy_colors.dart';
import '../../shared/section_card.dart';

enum _Health { fine, problem, offline }

/// Whether panels and battery are well. Only what a service says now: a saved copy could
/// hide a fault that came later.
class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.details});

  final PlantDetails details;

  static (_Health, String)? _ofSolar(SolarPlant? plant, AppLocalizations texts) => switch (plant) {
    SolarPlant(alertCount: final count?) when count > 0 => (_Health.problem, texts.statusSolarAlerts(count)),
    SolarPlant(isOnline: false) => (_Health.offline, texts.statusOffline),
    SolarPlant(isOnline: true, alertCount: 0) => (_Health.fine, texts.statusAllGood),
    SolarPlant(isOnline: true) => (_Health.fine, texts.statusOnline),
    _ => null,
  };

  static (_Health, String)? _ofBattery(BatteryPlant? plant, AppLocalizations texts) => switch (plant) {
    BatteryPlant(status: FoxStatus.online, faultCount: 0) => (_Health.fine, texts.statusAllGood),
    BatteryPlant(status: FoxStatus.online) => (_Health.fine, texts.statusOnline),
    BatteryPlant(status: FoxStatus.fault) => (_Health.problem, texts.statusBatteryFault),
    BatteryPlant(status: FoxStatus.offline) => (_Health.offline, texts.statusOffline),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final states = [
      (texts.panels, details.solar.error == null ? _ofSolar(details.solar.value, texts) : null),
      (texts.battery, details.battery.error == null ? _ofBattery(details.battery.value, texts) : null),
    ];
    if (states.every((s) => s.$2 == null)) return const SizedBox.shrink();
    return SectionCard(
      title: texts.plantStatus,
      child: Column(
        spacing: 12,
        children: [
          for (final (name, state) in states)
            if (state case (final health, final text)) _StateLine(name: name, health: health, text: text),
        ],
      ),
    );
  }
}

class _StateLine extends StatelessWidget {
  const _StateLine({required this.name, required this.health, required this.text});

  final String name;
  final _Health health;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          switch (health) {
            _Health.fine => Icon(Icons.check_circle_outline, color: EnergyColors.of(context).battery),
            _Health.problem => Icon(Icons.error_outline, color: theme.colorScheme.error),
            _Health.offline => Icon(Icons.cloud_off_outlined, color: muted),
          },
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(text),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
