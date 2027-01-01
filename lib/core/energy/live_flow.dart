import 'dart:math';

/// Power in kW at this moment. Null means unknown.
///
/// The two services refresh at different times, so [home] is indicative.
final class LiveFlow {
  const LiveFlow({
    this.production,
    this.gridImport,
    this.gridExport,
    this.batteryCharge,
    this.batteryDischarge,
    this.batteryLevel,
  });

  final double? production;
  final double? gridImport;
  final double? gridExport;
  final double? batteryCharge;
  final double? batteryDischarge;

  /// Percentage.
  final double? batteryLevel;

  double? get home => switch ((production, gridImport, gridExport, batteryCharge, batteryDischarge)) {
        (final production?, final bought?, final sold?, final charge?, final discharge?) =>
          max(0, production + bought + discharge - sold - charge),
        _ => null,
      };
}
