import 'dart:math';

import 'energy_slot.dart';

/// Totals over any number of slots, in kWh.
final class EnergySummary {
  const EnergySummary._({
    required this.production,
    required this.consumption,
    required this.gridImport,
    required this.gridExport,
    required this.batteryCharge,
    required this.batteryDischarge,
    required this.imbalance,
  });

  factory EnergySummary.of(Iterable<EnergySlot> slots) {
    double total(double Function(EnergySlot) flow) => slots.fold(0, (sum, slot) => sum + flow(slot));

    return EnergySummary._(
      production: total((s) => s.production),
      consumption: total((s) => s.consumption),
      gridImport: total((s) => s.gridImport),
      gridExport: total((s) => s.gridExport),
      batteryCharge: total((s) => s.batteryCharge),
      batteryDischarge: total((s) => s.batteryDischarge),
      imbalance: total((s) => s.imbalance),
    );
  }

  final double production;
  final double consumption;
  final double gridImport;
  final double gridExport;
  final double batteryCharge;
  final double batteryDischarge;
  final double imbalance;

  /// Production that stayed home, used at once or stored.
  double get selfConsumed => max(0, production - gridExport);

  /// Production used at the moment it was made, without going through the battery.
  double get usedDirectly => max(0, production - gridExport - batteryCharge);

  /// "Autoconsumo": the share of production that stayed home.
  double? get selfConsumptionRatio => production > 0 ? selfConsumed / production : null;

  /// "Autosufficienza": the share of consumption that did not come from the grid.
  double? get selfSufficiencyRatio =>
      consumption > 0 ? (1 - gridImport / consumption).clamp(0, 1).toDouble() : null;
}
