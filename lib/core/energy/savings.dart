import 'energy_summary.dart';
import 'period.dart';
import 'period_energy.dart';
import 'prices.dart';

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

  /// Gives every step of the period the price of its time. Null when the flows are unknown.
  static Savings? over(PeriodEnergy energy, PriceList prices) {
    final summary = energy.summary;
    if (summary == null) return null;
    // The hours of a day add up to less than the day, whose price is one.
    if (energy.period.kind == PeriodKind.day) return Savings.of(summary, prices.at(energy.period.start));
    return [
      for (final EnergyBucket(:start, :slot) in energy.buckets)
        if (slot != null) Savings.of(EnergySummary.of([slot]), prices.at(start)),
    ].reduce((a, b) => a._plus(b));
  }

  Savings _plus(Savings other) => Savings._(
        costWithoutPlant: costWithoutPlant + other.costWithoutPlant,
        actualCost: actualCost + other.actualCost,
        fromBattery: fromBattery + other.fromBattery,
      );

  final double costWithoutPlant;

  /// Negative when more was earned from selling than spent on buying.
  final double actualCost;

  /// Negative when the battery cost more than it gave back.
  final double fromBattery;

  double get total => costWithoutPlant - actualCost;
  double get fromPanels => total - fromBattery;
}
