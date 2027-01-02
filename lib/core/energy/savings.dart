import 'energy_summary.dart';
import 'inverter_use.dart';
import 'period.dart';
import 'period_energy.dart';
import 'prices.dart';

/// What the energy cost, against what it would have cost without the plant.
///
/// Energy only: fixed charges and the price of the plant are not included. For the battery
/// share, the production it stores could have been sold, the rest it stores was bought, and
/// what it gives to the house would have been bought.
///
/// Without the plant there would be no inverter either: what it uses is in the actual cost, but
/// not in the one without the plant. The battery bears it, because it is there for the battery.
final class Savings {
  const Savings._({required this.costWithoutPlant, required this.actualCost, required this.fromBattery});

  /// The inverter was [on] for that long.
  factory Savings.of(EnergySummary energy, EnergyPrices prices, {required Duration on}) {
    final ownUse = inverterUse(energy, on: on);
    return Savings._(
      costWithoutPlant: (energy.consumption - ownUse) * prices.buy,
      actualCost: energy.gridImport * prices.buy - energy.gridExport * prices.sell,
      fromBattery:
          (energy.batteryDischarge - energy.soldFromBattery - energy.storedFromGrid - ownUse) * prices.buy +
          (energy.soldFromBattery - energy.storedFromSun) * prices.sell,
    );
  }

  /// Gives every step of the period the price of its time. Null when the flows are unknown.
  static Savings? over(PeriodEnergy energy, PriceList prices) {
    final summary = energy.summary;
    if (summary == null) return null;
    // The hours of a day add up to less than the day, whose price is one.
    if (energy.period.kind == PeriodKind.day) {
      final on = energy.buckets.fold(Duration.zero, (sum, b) => sum + b.elapsed);
      return Savings.of(summary, prices.at(energy.period.start), on: on);
    }
    return [
      for (final EnergyBucket(:start, :slot, :elapsed) in energy.buckets)
        if (slot != null) Savings.of(EnergySummary.of([slot]), prices.at(start), on: elapsed),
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
