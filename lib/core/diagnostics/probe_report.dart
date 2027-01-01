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
    'Giorno ${_two(day.day)}/${_two(day.month)}/${day.year}',
    '',
    if (solar == null) 'SolarEdge: nessun dato' else ..._solarLines(production, solarTotal((r) => r.consumption)),
    '',
    if (fox == null) 'FoxESS: nessun dato' else ..._foxLines(fox, period),
    if (fox != null) 'Batteria, capacità nominale: ${_kwh(batteryCapacity)}',
    if (secondMeter != null) _secondMeterLine(diagnoseSecondMeter(secondMeter, solarProduction: production.kwh)),
    if (solar != null && fox != null) ...['', ..._mergedLines(PeriodEnergy.merge(period, solar: solar, fox: fox, total: total, now: period.end))],
  ].join('\n');
}

List<String> _solarLines(_Total production, _Total consumption) => [
      'Produzione SolarEdge: $production',
      if (consumption.kwh != null) 'Consumo secondo SolarEdge: $consumption',
    ];

List<String> _foxLines(FoxReport fox, Period period) {
  _Total total(List<double?> values) => _Total.of(period.buckets.map((b) => values[period.indexOf(b)]));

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

List<String> _mergedLines(PeriodEnergy energy) {
  final summary = energy.summary;
  final note = energy.hasCompleteTotals || summary == null ? '' : _partialNote;
  final imbalance = summary?.imbalance ?? 0;
  return [
    if (summary != null && energy.missingFromBuckets > 0)
      'Totali del giorno: prodotta ${_kwh(summary.production)}, prelevata ${_kwh(summary.gridImport)}, '
          'immessa ${_kwh(summary.gridExport)}, caricata ${_kwh(summary.batteryCharge)}, '
          'scaricata ${_kwh(summary.batteryDischarge)}',
    'Consumo ricalcolato: ${_kwh(summary?.consumption)}$note',
    'Autoconsumo: ${_percent(summary?.selfConsumptionRatio)}$note',
    'Autosufficienza: ${_percent(summary?.selfSufficiencyRatio)}$note',
    if (energy.gaps.isNotEmpty) 'Ore senza dati: ${energy.gaps.map((g) => g.hour).join(', ')}',
    if (imbalance > _noiseEnergyKwh) 'ATTENZIONE: i due sistemi non concordano per ${_kwh(imbalance)}.',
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
