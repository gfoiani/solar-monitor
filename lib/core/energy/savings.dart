import 'energy_summary.dart';

/// Average energy prices in euro per kWh, as read on the bill.
final class EnergyPrices {
  const EnergyPrices({required this.buy, required this.sell});

  final double buy;
  final double sell;
}

/// What the energy cost, against what it would have cost without the plant.
///
/// Energy only: fixed charges and the price of the plant are not included. The battery
/// share assumes that the battery is charged with surplus production, which could have been
/// sold, and that what it gives back would have been bought.
final class Savings {
  const Savings._({required this.costWithoutPlant, required this.actualCost, required this.fromBattery});

  factory Savings.of(EnergySummary energy, EnergyPrices prices) => Savings._(
        costWithoutPlant: energy.consumption * prices.buy,
        actualCost: energy.gridImport * prices.buy - energy.gridExport * prices.sell,
        fromBattery: energy.batteryDischarge * prices.buy - energy.batteryCharge * prices.sell,
      );

  final double costWithoutPlant;

  /// Negative when more was earned from selling than spent on buying.
  final double actualCost;

  /// Negative when the battery cost more than it gave back.
  final double fromBattery;

  double get total => costWithoutPlant - actualCost;
  double get fromPanels => total - fromBattery;
}
