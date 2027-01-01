import 'dart:math';

import 'energy_slot.dart';

/// Energy prices in euro per kWh.
abstract interface class Tariff {
  double importPriceAt(DateTime time);
  double exportPriceAt(DateTime time);
}

final class FlatTariff implements Tariff {
  const FlatTariff({required this.importPrice, required this.exportPrice});

  final double importPrice;
  final double exportPrice;

  @override
  double importPriceAt(DateTime time) => importPrice;

  @override
  double exportPriceAt(DateTime time) => exportPrice;
}

/// What the energy cost, against what it would have cost without the plant or without the
/// battery. Energy only: fixed charges and the price of the plant are not included.
///
/// The battery share is a slightly low estimate: working by the hour assumes that
/// production and use within the same hour always overlap.
final class Savings {
  const Savings._({
    required this.costWithoutPlant,
    required this.costWithoutBattery,
    required this.actualCost,
  });

  factory Savings.of(Iterable<EnergySlot> slots, Tariff tariff) {
    double cost(double Function(EnergySlot) bought, double Function(EnergySlot) sold) => slots.fold(
          0,
          (sum, slot) =>
              sum +
              bought(slot) * tariff.importPriceAt(slot.start) -
              sold(slot) * tariff.exportPriceAt(slot.start),
        );

    return Savings._(
      costWithoutPlant: cost((s) => s.consumption, (_) => 0),
      costWithoutBattery: cost(
        (s) => max(0, s.consumption - s.production),
        (s) => max(0, s.production - s.consumption),
      ),
      actualCost: cost((s) => s.gridImport, (s) => s.gridExport),
    );
  }

  final double costWithoutPlant;
  final double costWithoutBattery;
  final double actualCost;

  double get fromPanels => costWithoutPlant - costWithoutBattery;

  /// Negative when the battery cost more than it gave back.
  double get fromBattery => costWithoutBattery - actualCost;

  double get total => costWithoutPlant - actualCost;
}
