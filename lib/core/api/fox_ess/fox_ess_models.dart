final class FoxDevice {
  const FoxDevice({
    required this.serial,
    required this.model,
    required this.stationName,
    required this.hasBattery,
    required this.hasPv,
  });

  static FoxDevice? fromJson(Map<String, dynamic> json) => switch (json['deviceSN']) {
        final String serial when serial.isNotEmpty => FoxDevice(
            serial: serial,
            model: json['deviceType']?.toString() ?? '',
            stationName: json['stationName']?.toString() ?? '',
            hasBattery: json['hasBattery'] == true,
            hasPv: json['hasPV'] == true,
          ),
        _ => null,
      };

  final String serial;
  final String model;
  final String stationName;
  final bool hasBattery;
  final bool hasPv;
}

/// FoxESS energy over one period in kWh, one value for each hour, day or month. Null where
/// nothing was reported.
final class FoxReport {
  const FoxReport({
    required this.gridImport,
    required this.gridExport,
    required this.batteryCharge,
    required this.batteryDischarge,
    required this.load,
    required this.production,
  });

  // The names, spelling included, that the FoxESS API uses.
  static const _gridImport = 'gridConsumption';
  static const _gridExport = 'feedin';
  static const _charge = 'chargeEnergyToTal';
  static const _discharge = 'dischargeEnergyToTal';
  static const _load = 'loads';
  static const _production = 'PVEnergyTotal';
  static const variables = [_gridImport, _gridExport, _charge, _discharge, _load, _production];

  /// Reads the API answer, and what [toSeries] wrote.
  factory FoxReport.fromSeries(List<Map<String, dynamic>> series, {required int length}) {
    List<double?> read(String variable) {
      final values = series.where((s) => s['variable'] == variable).firstOrNull?['values'];
      final known = values is List ? values : const <Object?>[];
      return List.unmodifiable([
        for (var i = 0; i < length; i++)
          if (i < known.length && known[i] is num) (known[i] as num).toDouble() else null,
      ]);
    }

    return FoxReport(
      gridImport: read(_gridImport),
      gridExport: read(_gridExport),
      batteryCharge: read(_charge),
      batteryDischarge: read(_discharge),
      load: read(_load),
      production: read(_production),
    );
  }

  /// One value for each of [parts], taken from a report at an index. Null where unknown.
  factory FoxReport.pick(List<({FoxReport report, int index})?> parts) {
    List<double?> read(List<double?> Function(FoxReport) series) => List.unmodifiable([
          for (final part in parts) part == null ? null : series(part.report)[part.index],
        ]);

    return FoxReport(
      gridImport: read((r) => r.gridImport),
      gridExport: read((r) => r.gridExport),
      batteryCharge: read((r) => r.batteryCharge),
      batteryDischarge: read((r) => r.batteryDischarge),
      load: read((r) => r.load),
      production: read((r) => r.production),
    );
  }

  final List<double?> gridImport;
  final List<double?> gridExport;
  final List<double?> batteryCharge;
  final List<double?> batteryDischarge;
  final List<double?> load;
  final List<double?> production;

  List<List<double?>> get _flows => [gridImport, gridExport, batteryCharge, batteryDischarge];

  bool get hasData => _flows.any((flow) => flow.nonNulls.isNotEmpty);

  /// Whether every flow is known at [index].
  bool isKnownAt(int index) => _flows.every((flow) => flow[index] != null);

  List<Map<String, Object>> toSeries() => [
        {'variable': _gridImport, 'values': gridImport},
        {'variable': _gridExport, 'values': gridExport},
        {'variable': _charge, 'values': batteryCharge},
        {'variable': _discharge, 'values': batteryDischarge},
        {'variable': _load, 'values': load},
        {'variable': _production, 'values': production},
      ];
}

/// The flows at this moment in kW, and the battery level as a percentage.
final class FoxLive {
  const FoxLive({
    this.gridImport,
    this.gridExport,
    this.batteryCharge,
    this.batteryDischarge,
    this.batteryLevel,
    this.time,
  });

  static const variables = [
    'gridConsumptionPower',
    'feedinPower',
    'batChargePower',
    'batDischargePower',
    'SoC',
    'SoC_1',
  ];

  factory FoxLive.fromSeries(List<Map<String, dynamic>> series, {Object? time}) {
    double? read(String variable) => switch (series.where((s) => s['variable'] == variable).firstOrNull) {
          {'value': final num value} => value.toDouble(),
          _ => null,
        };

    return FoxLive(
      gridImport: read('gridConsumptionPower'),
      gridExport: read('feedinPower'),
      batteryCharge: read('batChargePower'),
      batteryDischarge: read('batDischargePower'),
      // Some inverters number their batteries.
      batteryLevel: read('SoC') ?? read('SoC_1'),
      time: time is String ? _parseTime(time) : null,
    );
  }

  /// Reads `2026-12-31 12:00:00 CET+0100`.
  static DateTime? _parseTime(String text) {
    final match = RegExp(r'^(\S+) (\S+) .*?([+-]\d{4})$').firstMatch(text);
    return match == null ? null : DateTime.tryParse('${match[1]}T${match[2]}${match[3]}')?.toLocal();
  }

  final double? gridImport;
  final double? gridExport;
  final double? batteryCharge;
  final double? batteryDischarge;
  final double? batteryLevel;

  /// When the inverter sent these values: FoxESS repeats the last ones while it is offline.
  final DateTime? time;
}
