import '../../energy/daylight.dart';

/// What SolarEdge measured in one hour, day or month, in kWh. Null means "not reported", never zero.
final class SiteEnergyReading {
  const SiteEnergyReading({
    required this.start,
    this.production,
    this.consumption,
    this.gridImport,
    this.gridExport,
  });

  /// Reads one measurement of the dashboard: watt-hours or, for an hour, its mean watts,
  /// which are the same number. Returns null when the entry has no usable time.
  static SiteEnergyReading? fromMeasurement(Map<String, dynamic> json) {
    final start = _wallClock(json['measurementTime']);
    if (start == null) return null;
    return SiteEnergyReading(
      start: start,
      production: _kwh(json['production']),
      consumption: _kwh(json['consumption']),
      gridImport: _kwh(json['import']),
      gridExport: _kwh(json['export']),
    );
  }

  /// Reads back what [toJson] wrote.
  static List<SiteEnergyReading> listFromJson(List<Map<String, dynamic>> json) => List.unmodifiable([
        for (final item in json)
          if (DateTime.tryParse('${item['start']}') case final start?)
            SiteEnergyReading(start: start, production: switch (item['production']) {
              final num kwh => kwh.toDouble(),
              _ => null,
            }),
      ]);

  /// At night the inverter sleeps and reports nothing: that is a known zero, not a gap.
  SiteEnergyReading get withSleepAsZero => production != null || !isDarkHour(start)
      ? this
      : SiteEnergyReading(
          start: start,
          production: 0,
          consumption: consumption,
          gridImport: gridImport,
          gridExport: gridExport,
        );

  /// For the saved copy: production is the only value the app takes from SolarEdge.
  Map<String, Object?> toJson() => {'start': start.toIso8601String(), 'production': production};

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
