enum FoxStatus { online, fault, offline }

// Battery modules by type: these hold energy, while the "bcu" only controls them.
const _storageModules = {'bmu', 'slave'};
const _controlModule = 'bcu';

/// What the battery is made of and how it is doing. Null where FoxESS did not say. It never
/// holds serial numbers: screens can be shared.
final class BatteryPlant {
  const BatteryPlant({
    this.inverterModel,
    this.inverterPowerKw,
    this.status,
    this.faultCount,
    this.capacityKwh,
    this.moduleCount,
    this.moduleModel,
    this.cycles,
    this.minChargePercent,
  });

  /// Joins the answers about the inverter, its settings and its current values.
  factory BatteryPlant.fromAnswers({required Object? detail, Object? charge, List<Map<String, dynamic>>? values}) {
    final device = detail is Map<String, dynamic> ? detail : const <String, dynamic>{};
    final models = {for (final module in _storageOf(device)) module['model']};
    int? read(String variable) => _wholeNumber(values?.where((v) => v['variable'] == variable).firstOrNull?['value']);
    final faults = read('currentFaultCount');

    return BatteryPlant(
      inverterModel: _text(device['deviceType']),
      inverterPowerKw: _positive(device['capacity']),
      status: _status(device['status'], faults: faults ?? 0),
      faultCount: faults,
      capacityKwh: capacityFrom(detail),
      moduleCount: _positive(_storageOf(device).length)?.toInt(),
      moduleModel: models.length == 1 ? _text(models.single) : null,
      // This battery sends 0 for what it does not measure, such as its health.
      cycles: _positive(read('batCycleCount'))?.toInt(),
      // The house is on the grid: the other limit is for when the grid is down.
      minChargePercent: charge is Map<String, dynamic>
          ? _wholeNumber(charge['minSocOnGrid']) ?? _wholeNumber(charge['minSoc'])
          : null,
    );
  }

  factory BatteryPlant.fromJson(Map<String, dynamic> json) => BatteryPlant(
    inverterModel: _text(json['inverterModel']),
    inverterPowerKw: _positive(json['inverterPowerKw']),
    status: FoxStatus.values.where((s) => s.name == json['status']).firstOrNull,
    faultCount: _wholeNumber(json['faultCount']),
    capacityKwh: _positive(json['capacityKwh']),
    moduleCount: _wholeNumber(json['moduleCount']),
    moduleModel: _text(json['moduleModel']),
    cycles: _wholeNumber(json['cycles']),
    minChargePercent: _wholeNumber(json['minChargePercent']),
  );

  static const variables = ['batCycleCount', 'currentFaultCount'];

  final String? inverterModel;
  final double? inverterPowerKw;
  final FoxStatus? status;

  /// Null when nobody could ask: not the same as none.
  final int? faultCount;
  final double? capacityKwh;
  final int? moduleCount;

  /// Null also when the modules are not all the same.
  final String? moduleModel;
  final int? cycles;
  final int? minChargePercent;

  Map<String, Object?> toJson() => {
    'inverterModel': inverterModel,
    'inverterPowerKw': inverterPowerKw,
    'status': status?.name,
    'faultCount': faultCount,
    'capacityKwh': capacityKwh,
    'moduleCount': moduleCount,
    'moduleModel': moduleModel,
    'cycles': cycles,
    'minChargePercent': minChargePercent,
  };

  /// While the inverter is offline FoxESS repeats its last values, faults included.
  static FoxStatus? _status(Object? code, {required int faults}) => switch (code) {
    1 => faults > 0 ? FoxStatus.fault : FoxStatus.online,
    2 => FoxStatus.fault,
    3 => FoxStatus.offline,
    _ => null,
  };

  static List<Map<String, dynamic>> _modulesOf(Map<String, dynamic> device) => switch (device['batteryList']) {
    final List<dynamic> list => list.whereType<Map<String, dynamic>>().toList(),
    _ => const [],
  };

  static List<Map<String, dynamic>> _storageOf(Map<String, dynamic> device) =>
      _modulesOf(device).where((m) => _storageModules.contains(m['type'])).toList();

  /// Nominal capacity in kWh: the sum of the modules, reported in Wh. Null if any of them,
  /// or the meaning of its type, is unknown.
  static double? capacityFrom(Object? detail) {
    if (detail is! Map<String, dynamic>) return null;
    final storage = _storageOf(detail).map((m) => _positive(m['capacity'])).toList();
    final isUnclear = _modulesOf(detail).any(
      (m) => m['type'] != _controlModule && !_storageModules.contains(m['type']) && _positive(m['capacity']) != null,
    );
    if (storage.isEmpty || isUnclear || storage.contains(null)) return null;
    return storage.nonNulls.reduce((a, b) => a + b) / 1000;
  }

  static double? _positive(Object? value) => value is num && value > 0 ? value.toDouble() : null;

  static String? _text(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

  /// FoxESS sends some numbers as text.
  static int? _wholeNumber(Object? value) => switch (value) {
    final num number => number.toInt(),
    final String text => int.tryParse(text),
    _ => null,
  };
}
