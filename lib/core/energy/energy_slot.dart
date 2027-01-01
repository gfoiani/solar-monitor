import 'dart:math';

/// The energy flows of one hour, in kWh. Exists only when every flow is known.
///
/// FoxESS may measure the battery on its direct-current side. If so, the conversion losses
/// end up in [consumption].
final class EnergySlot {
  const EnergySlot({
    required this.start,
    required this.production,
    required this.gridImport,
    required this.gridExport,
    required this.batteryCharge,
    required this.batteryDischarge,
  });

  final DateTime start;
  final double production;
  final double gridImport;
  final double gridExport;
  final double batteryCharge;
  final double batteryDischarge;

  double get _balance => production + gridImport + batteryDischarge - gridExport - batteryCharge;

  double get consumption => max(0, _balance);

  /// How far the meters disagree: above zero, more energy left the house than entered it.
  double get imbalance => max(0, -_balance);
}
