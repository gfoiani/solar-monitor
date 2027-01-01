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
    required this.soldFromSun,
    required this.storedFromSun,
    required this.soldFromBattery,
    required this.storedFromGrid,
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
      soldFromSun: total((s) => s.soldFromSun),
      storedFromSun: total((s) => s.storedFromSun),
      soldFromBattery: total((s) => s.soldFromBattery),
      storedFromGrid: total((s) => s.storedFromGrid),
    );
  }

  final double production;
  final double consumption;
  final double gridImport;
  final double gridExport;
  final double batteryCharge;
  final double batteryDischarge;
  final double imbalance;

  /// Where the energy sold or stored came from, told slot by slot: on the totals of a month, a battery
  /// charged from the grid on one day would seem charged by the sun of another.
  final double soldFromSun;
  final double storedFromSun;
  final double soldFromBattery;
  final double storedFromGrid;

  /// Production that stayed home, used at once or stored.
  double get selfConsumed => max(0, production - soldFromSun);

  // The energy used at home has three parts, which add up to it: the one below, the battery
  // and the grid.

  /// Production used at the moment it was made, without going through the battery.
  double get usedDirectly => max(0, selfConsumed - storedFromSun);

  /// Bought energy used at home, at once or through the battery.
  double get boughtForHome => min(gridImport, _notDirect);

  /// What the battery gave to the house, beyond the bought energy it had been charged with.
  double get batteryUsed =>
      (batteryDischarge - soldFromBattery - storedFromGrid).clamp(0, _notDirect - boughtForHome).toDouble();

  double get _notDirect => max(0, consumption - usedDirectly);

  /// "Autoconsumo": the share of production that stayed home.
  double? get selfConsumptionRatio => production > 0 ? selfConsumed / production : null;

  /// "Autosufficienza": the share of consumption that did not come from the grid.
  double? get selfSufficiencyRatio => consumption > 0 ? 1 - boughtForHome / consumption : null;
}
