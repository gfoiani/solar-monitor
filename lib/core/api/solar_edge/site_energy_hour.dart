/// What SolarEdge measured in one hour, in kWh. Null means "not reported", never zero.
final class SiteEnergyHour {
  const SiteEnergyHour({
    required this.start,
    this.production,
    this.consumption,
    this.gridImport,
    this.gridExport,
  });

  /// Reads one entry of the dashboard power response, which gives the mean watts of the
  /// hour. Returns null when the entry has no usable time.
  static SiteEnergyHour? fromPowerJson(Map<String, dynamic> json) {
    final start = _wallClock(json['measurementTime']);
    if (start == null) return null;
    return SiteEnergyHour(
      start: start,
      production: _kwh(json['production']),
      consumption: _kwh(json['consumption']),
      gridImport: _kwh(json['import']),
      gridExport: _kwh(json['export']),
    );
  }

  /// In the plant's local time.
  final DateTime start;
  final double? production;
  final double? consumption;
  final double? gridImport;
  final double? gridExport;

  static double? _kwh(Object? watts) => watts is num ? watts / 1000 : null;

  /// Drops the offset, which is the plant's own, to keep its wall-clock time.
  static DateTime? _wallClock(Object? raw) => raw is String
      ? DateTime.tryParse(raw.replaceFirst(RegExp(r'(Z|[+-]\d{2}:?\d{2})$'), ''))
      : null;
}
