import 'dart:math';

/// The energy flows of one hour, day or month, in kWh. Exists only when every flow is known.
///
/// FoxESS may measure the battery on its direct-current side. If so, the conversion losses
/// end up in [consumption].
final class EnergySlot {
  const EnergySlot({
    required this.production,
    required this.gridImport,
    required this.gridExport,
    required this.batteryCharge,
    required this.batteryDischarge,
  });

  final double production;
  final double gridImport;
  final double gridExport;
  final double batteryCharge;
  final double batteryDischarge;

  // What was sold or stored came first from the panels, and only the rest from the battery or
  // the grid. Each is capped to what its source gave, because the meters can disagree.

  double get soldFromSun => min(gridExport, production);
  double get storedFromSun => min(batteryCharge, production - soldFromSun);
  double get soldFromBattery => min(gridExport - soldFromSun, batteryDischarge);
  double get storedFromGrid => min(batteryCharge - storedFromSun, gridImport);

  double get _balance => production + gridImport + batteryDischarge - gridExport - batteryCharge;

  double get consumption => max(0, _balance);

  /// How far the meters disagree: above zero, more energy left the house than entered it.
  double get imbalance => max(0, -_balance);
}
