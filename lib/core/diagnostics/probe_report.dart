import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../energy/period.dart';
import '../energy/period_energy.dart';

// Below these values a reading is meter noise.
const _noisePowerKw = 0.05;
const _noiseEnergyKwh = 0.05;

/// Whether the second FoxESS meter (CT2) sees the SolarEdge panels.
///
/// [silent] needs real readings near zero: no readings at all may just mean that the
/// inverter was offline.
enum SecondMeter { measuring, silent, unknown }

SecondMeter diagnoseSecondMeter(List<double> samples, {required double? solarProduction}) {
  if (samples.any((kw) => kw.abs() > _noisePowerKw)) return SecondMeter.measuring;
  return samples.isNotEmpty && (solarProduction ?? 0) > _noiseEnergyKwh ? SecondMeter.silent : SecondMeter.unknown;
}

/// The text that `tool/probe.dart` prints. A null argument means that the service, or that
/// reading, was not available.
String buildProbeReport({
  required DateTime day,
  required List<SiteEnergyReading>? solar,
  required FoxReport? fox,
  required List<double>? secondMeter,
  double? batteryCapacity,
  DayTotal? total,
}) {
  final period = Period.day(day);
  _Total solarTotal(double? Function(SiteEnergyReading) value) =>
      _Total.of(period.buckets.map((b) => sumAt(period, b, solar ?? const [], value)));
  final production = solarTotal((r) => r.production);
  return [
    'Day ${day.year}-${_two(day.month)}-${_two(day.day)}',
    '',
    if (solar == null) 'SolarEdge: no data' else ..._solarLines(production, solarTotal((r) => r.consumption)),
    '',
    if (fox == null) 'FoxESS: no data' else ..._foxLines(fox, period),
    if (fox != null) 'Battery, nominal capacity: ${_kwh(batteryCapacity)}',
    if (secondMeter != null) _secondMeterLine(diagnoseSecondMeter(secondMeter, solarProduction: production.kwh)),
    if (solar != null && fox != null) ...[
      '',
      ..._mergedLines(PeriodEnergy.merge(period, solar: solar, fox: fox, total: total, now: period.end)),
    ],
  ].join('\n');
}

List<String> _solarLines(_Total production, _Total consumption) => [
  'SolarEdge production: $production',
  if (consumption.kwh != null) 'Consumption according to SolarEdge: $consumption',
];

List<String> _foxLines(FoxReport fox, Period period) {
  _Total total(List<double?> values) => _Total.of(period.buckets.map((b) => values[period.indexOf(b)]));

  final charge = total(fox.batteryCharge);
  final discharge = total(fox.batteryDischarge);
  final isBatteryStill =
      charge.isComplete && discharge.isComplete && (charge.kwh ?? 0) + (discharge.kwh ?? 0) < _noiseEnergyKwh;
  return [
    'Production according to FoxESS: ${total(fox.production)}',
    'Consumption according to FoxESS: ${total(fox.load)}',
    'Bought from the grid: ${total(fox.gridImport)}',
    'Sold to the grid: ${total(fox.gridExport)}',
    'Battery, charged: $charge',
    'Battery, discharged: $discharge',
    if (isBatteryStill) 'WARNING: The battery did not work on this day.',
  ];
}

String _secondMeterLine(SecondMeter state) => switch (state) {
  SecondMeter.measuring => 'Second meter (CT2): it measures power.',
  SecondMeter.silent => 'Second meter (CT2): no readings, although the panels worked. Missing or not active.',
  SecondMeter.unknown => 'Second meter (CT2): cannot tell, it takes readings from a day with production.',
};

List<String> _mergedLines(PeriodEnergy energy) {
  final summary = energy.summary;
  final note = energy.hasCompleteTotals || summary == null ? '' : _partialNote;
  final imbalance = summary?.imbalance ?? 0;
  return [
    if (summary != null && energy.missingFromBuckets > 0)
      'Totals of the day: produced ${_kwh(summary.production)}, bought ${_kwh(summary.gridImport)}, '
          'sold ${_kwh(summary.gridExport)}, charged ${_kwh(summary.batteryCharge)}, '
          'discharged ${_kwh(summary.batteryDischarge)}',
    'Recalculated consumption: ${_kwh(summary?.consumption)}$note',
    'Self-consumption: ${_percent(summary?.selfConsumptionRatio)}$note',
    'Self-sufficiency: ${_percent(summary?.selfSufficiencyRatio)}$note',
    if (energy.gaps.isNotEmpty) 'Hours without data: ${energy.gaps.map((g) => g.hour).join(', ')}',
    if (imbalance > _noiseEnergyKwh) 'WARNING: the two systems disagree by ${_kwh(imbalance)}.',
  ];
}

const _partialNote = ' (partial)';

/// A sum that remembers whether every hour was known, so that missing data never passes
/// for a full day or for zero.
final class _Total {
  const _Total._(this.kwh, {required this.isComplete});

  factory _Total.of(Iterable<double?> hours) {
    final known = hours.nonNulls;
    return _Total._(known.isEmpty ? null : known.reduce((a, b) => a + b), isComplete: known.length == hours.length);
  }

  final double? kwh;
  final bool isComplete;

  @override
  String toString() => '${_kwh(kwh)}${kwh == null || isComplete ? '' : _partialNote}';
}

String _two(int value) => '$value'.padLeft(2, '0');
String _kwh(double? value) => value == null ? 'n/a' : '${value.toStringAsFixed(2)} kWh';
String _percent(double? ratio) => ratio == null ? 'n/a' : '${(ratio * 100).round()}%';
