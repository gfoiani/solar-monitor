const hoursPerDay = 24;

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

/// One day of FoxESS energy in kWh: 24 values each, null where nothing was reported.
final class FoxDayReport {
  const FoxDayReport({
    required this.gridImport,
    required this.gridExport,
    required this.batteryCharge,
    required this.batteryDischarge,
    required this.load,
    required this.production,
  });

  /// The names, spelling included, that the FoxESS API uses.
  static const variables = [
    'gridConsumption',
    'feedin',
    'chargeEnergyToTal',
    'dischargeEnergyToTal',
    'loads',
    'PVEnergyTotal',
  ];

  factory FoxDayReport.fromJson(List<Map<String, dynamic>> series) {
    List<double?> read(String variable) {
      final values = series.where((s) => s['variable'] == variable).firstOrNull?['values'];
      final known = values is List ? values : const <Object?>[];
      return List.unmodifiable([
        for (var hour = 0; hour < hoursPerDay; hour++)
          if (hour < known.length && known[hour] is num) (known[hour] as num).toDouble() else null,
      ]);
    }

    return FoxDayReport(
      gridImport: read('gridConsumption'),
      gridExport: read('feedin'),
      batteryCharge: read('chargeEnergyToTal'),
      batteryDischarge: read('dischargeEnergyToTal'),
      load: read('loads'),
      production: read('PVEnergyTotal'),
    );
  }

  final List<double?> gridImport;
  final List<double?> gridExport;
  final List<double?> batteryCharge;
  final List<double?> batteryDischarge;
  final List<double?> load;
  final List<double?> production;
}
