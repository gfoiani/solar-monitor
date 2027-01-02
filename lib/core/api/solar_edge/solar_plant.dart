typedef SolarInverter = ({String model, double? powerKw});

/// What the panels are made of and how they are doing. Null where SolarEdge did not say.
/// It never holds serial numbers nor the address: screens can be shared.
final class SolarPlant {
  const SolarPlant({
    this.peakPowerKw,
    this.installedOn,
    this.panelCount,
    this.panelModel,
    this.inverters = const [],
    this.co2SavedKg,
    this.isOnline,
    this.alertCount,
  });

  factory SolarPlant.fromJson(Map<String, dynamic> json) => SolarPlant(
    peakPowerKw: readNumber(json['peakPowerKw']),
    installedOn: readDay(json['installedOn']),
    panelCount: readNumber(json['panelCount'])?.toInt(),
    panelModel: readText(json['panelModel']),
    inverters: switch (json['inverters']) {
      final List<dynamic> list => List.unmodifiable([
        for (final item in list)
          if (item case {'model': final String model}) (model: model, powerKw: readNumber(item['powerKw'])),
      ]),
      _ => const [],
    },
    co2SavedKg: readNumber(json['co2SavedKg']),
    isOnline: json['isOnline'] is bool ? json['isOnline'] as bool : null,
    alertCount: readNumber(json['alertCount'])?.toInt(),
  );

  final double? peakPowerKw;
  final DateTime? installedOn;

  /// As many as the optimizers, which sit one behind each panel.
  final int? panelCount;
  final String? panelModel;
  final List<SolarInverter> inverters;
  final double? co2SavedKg;
  final bool? isOnline;

  /// Those still open.
  final int? alertCount;

  /// Takes from an [older] answer what this one leaves out and does not change by itself.
  /// The state, and what grows, would be passed off as current.
  SolarPlant completedFrom(SolarPlant? older) => SolarPlant(
    peakPowerKw: peakPowerKw ?? older?.peakPowerKw,
    installedOn: installedOn ?? older?.installedOn,
    panelCount: panelCount ?? older?.panelCount,
    panelModel: panelModel ?? older?.panelModel,
    inverters: inverters.isEmpty && older != null ? older.inverters : inverters,
    co2SavedKg: co2SavedKg,
    isOnline: isOnline,
    alertCount: alertCount,
  );

  Map<String, Object?> toJson() => {
    'peakPowerKw': peakPowerKw,
    'installedOn': installedOn?.toIso8601String(),
    'panelCount': panelCount,
    'panelModel': panelModel,
    'inverters': [
      for (final (:model, :powerKw) in inverters) {'model': model, 'powerKw': powerKw},
    ],
    'co2SavedKg': co2SavedKg,
    'isOnline': isOnline,
    'alertCount': alertCount,
  };
}

double? readNumber(Object? value) => value is num ? value.toDouble() : null;

String? readText(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

/// The calendar day a date begins with. Its time zone is that of the plant, and moving it
/// to the one of the phone could change the day.
DateTime? readDay(Object? value) =>
    value is String && value.length >= _dayLength ? DateTime.tryParse(value.substring(0, _dayLength)) : null;

const _dayLength = 'yyyy-mm-dd'.length;
