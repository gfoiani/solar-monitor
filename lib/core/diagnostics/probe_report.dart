import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_hour.dart';
import '../energy/day_merge.dart';
import '../energy/energy_summary.dart';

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
  required List<SiteEnergyHour>? solar,
  required FoxDayReport? fox,
  required List<double>? secondMeter,
}) {
  final hours = hoursOf(day);
  final production = _Total.of(hours.map((h) => readingAt(day, h, solar ?? const [], (r) => r.production)));
  return [
    'Giorno ${_two(day.day)}/${_two(day.month)}/${day.year}',
    '',
    if (solar == null) 'SolarEdge: nessun dato' else ..._solarLines(
        production,
        _Total.of(hours.map((h) => readingAt(day, h, solar, (r) => r.consumption))),
      ),
    '',
    if (fox == null) 'FoxESS: nessun dato' else ..._foxLines(fox, hours),
    if (secondMeter != null) _secondMeterLine(diagnoseSecondMeter(secondMeter, solarProduction: production.kwh)),
    if (solar != null && fox != null) ...['', ..._mergedLines(mergeDay(day, solar, fox))],
  ].join('\n');
}

List<String> _solarLines(_Total production, _Total consumption) => [
      'Produzione SolarEdge: $production',
      if (consumption.kwh != null) 'Consumo secondo SolarEdge: $consumption',
    ];

List<String> _foxLines(FoxDayReport fox, List<int> hours) {
  _Total total(List<double?> values) => _Total.of(hours.map((h) => values[h]));

  final charge = total(fox.batteryCharge);
  final discharge = total(fox.batteryDischarge);
  final isBatteryStill = charge.isComplete &&
      discharge.isComplete &&
      (charge.kwh ?? 0) + (discharge.kwh ?? 0) < _noiseEnergyKwh;
  return [
    'Produzione secondo FoxESS: ${total(fox.production)}',
    'Consumo secondo FoxESS: ${total(fox.load)}',
    'Prelievo dalla rete: ${total(fox.gridImport)}',
    'Immissione in rete: ${total(fox.gridExport)}',
    'Batteria, carica: $charge',
    'Batteria, scarica: $discharge',
    if (isBatteryStill) 'ATTENZIONE: La batteria non ha lavorato in questo giorno.',
  ];
}

String _secondMeterLine(SecondMeter state) => switch (state) {
      SecondMeter.measuring => 'Secondo sensore (CT2): misura potenza.',
      SecondMeter.silent =>
        'Secondo sensore (CT2): nessuna misura, anche se i pannelli hanno prodotto. Manca o non è attivo.',
      SecondMeter.unknown => 'Secondo sensore (CT2): non valutabile, servono letture in un giorno con produzione.',
    };

List<String> _mergedLines(MergedDay merged) {
  final summary = EnergySummary.of(merged.slots);
  final isPartial = merged.missingHours.isNotEmpty;
  final note = isPartial ? _partialNote : '';
  final consumption = merged.slots.isEmpty ? null : summary.consumption;
  return [
    'Consumo ricalcolato: ${_kwh(consumption)}$note',
    'Autoconsumo: ${_percent(summary.selfConsumptionRatio)}$note',
    'Autosufficienza: ${_percent(summary.selfSufficiencyRatio)}$note',
    if (isPartial) 'Ore senza dati: ${merged.missingHours.join(', ')}',
    if (summary.imbalance > _noiseEnergyKwh)
      'ATTENZIONE: i due sistemi non concordano per ${_kwh(summary.imbalance)}.',
  ];
}

const _partialNote = ' (parziale)';

/// A sum that remembers whether every hour was known, so that missing data never passes
/// for a full day or for zero.
final class _Total {
  const _Total._(this.kwh, {required this.isComplete});

  factory _Total.of(Iterable<double?> hours) {
    final known = hours.nonNulls;
    return _Total._(
      known.isEmpty ? null : known.reduce((a, b) => a + b),
      isComplete: known.length == hours.length,
    );
  }

  final double? kwh;
  final bool isComplete;

  @override
  String toString() => '${_kwh(kwh)}${kwh == null || isComplete ? '' : _partialNote}';
}

String _two(int value) => '$value'.padLeft(2, '0');
String _kwh(double? value) =>
    value == null ? 'n.d.' : '${value.toStringAsFixed(2).replaceAll('.', ',')} kWh';
String _percent(double? ratio) => ratio == null ? 'n.d.' : '${(ratio * 100).round()}%';
