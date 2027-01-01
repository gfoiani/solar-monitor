import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/diagnostics/probe_report.dart';

final _day = DateTime(2026, 12, 31);

final _solar = [
  for (var h = 0; h < 24; h++) SiteEnergyReading(start: DateTime(2026, 12, 31, h), production: h == 12 ? 2 : 0),
];

FoxReport _fox({double charge = 0}) => FoxReport(
      gridImport: [8.9, ...List.filled(23, 0)],
      gridExport: List.filled(24, 0),
      batteryCharge: [charge, ...List.filled(23, 0)],
      batteryDischarge: List.filled(24, 0),
      load: [8.9, ...List.filled(23, 0)],
      production: List.filled(24, 0),
    );

void main() {
  group('diagnoseSecondMeter', () {
    test('says it measures the panels when it sees power', () {
      expect(diagnoseSecondMeter([0, 0, -1.8, 0.02], solarProduction: 2), SecondMeter.measuring);
    });

    test('says it is silent when the panels worked and it saw nothing', () {
      expect(diagnoseSecondMeter([0, 0.01, 0], solarProduction: 2), SecondMeter.silent);
    });

    test('draws no conclusion from a day without readings', () {
      expect(diagnoseSecondMeter([], solarProduction: 2), SecondMeter.unknown);
    });

    test('draws no conclusion without production to compare with', () {
      expect(diagnoseSecondMeter([0, 0], solarProduction: 0), SecondMeter.unknown);
      expect(diagnoseSecondMeter([0, 0], solarProduction: null), SecondMeter.unknown);
    });
  });

  group('buildProbeReport', () {
    test('says the capacity of the battery, or that it is unknown', () {
      String report(double? capacity) =>
          buildProbeReport(day: _day, solar: null, fox: _fox(), secondMeter: null, batteryCapacity: capacity);

      expect(report(10.4), contains('capacità nominale: 10,40 kWh'));
      expect(report(null), contains('capacità nominale: n.d.'));
    });

    test('compares FoxESS consumption with the recalculated one', () {
      final text = buildProbeReport(day: _day, solar: _solar, fox: _fox(), secondMeter: [0]);

      expect(text, contains('31/12/2026'));
      expect(text, contains('Consumo secondo FoxESS: 8,90 kWh'));
      expect(text, contains('Consumo ricalcolato: 10,90 kWh'));
      expect(text, contains('CT2'));
    });

    test('points out a battery that never moved', () {
      final still = buildProbeReport(day: _day, solar: _solar, fox: _fox(), secondMeter: null);
      final moving = buildProbeReport(day: _day, solar: _solar, fox: _fox(charge: 1), secondMeter: null);

      expect(still, contains('La batteria non ha lavorato'));
      expect(moving, isNot(contains('La batteria non ha lavorato')));
    });

    test('works with SolarEdge alone', () {
      final text = buildProbeReport(day: _day, solar: _solar, fox: null, secondMeter: null);

      expect(text, contains('Produzione SolarEdge: 2,00 kWh'));
      expect(text, contains('FoxESS: nessun dato'));
      expect(text, isNot(contains('Consumo ricalcolato')));
    });

    test('marks every incomplete total and percentage as partial', () {
      final text = buildProbeReport(
        day: _day,
        solar: _solar.sublist(0, 20),
        fox: FoxReport(
          gridImport: [null, ...List.filled(23, 0.1)],
          gridExport: List.filled(24, 0),
          batteryCharge: [0, ...List.filled(23, null)],
          batteryDischarge: List.filled(24, 0),
          load: List.filled(24, 0.1),
          production: List.filled(24, 0),
        ),
        secondMeter: null,
      );

      expect(text, contains('Produzione SolarEdge: 2,00 kWh (parziale)'));
      expect(text, contains('Prelievo dalla rete: 2,30 kWh (parziale)'));
      expect(text, contains('Consumo secondo FoxESS: 2,40 kWh\n'));
      expect(text, isNot(contains('La batteria non ha lavorato')), reason: 'one known hour proves nothing');
    });

    test('warns when hours are missing', () {
      final text = buildProbeReport(day: _day, solar: _solar.sublist(0, 20), fox: _fox(), secondMeter: null);

      expect(text, contains('Ore senza dati: 20, 21, 22, 23'));
      expect(text, contains('Autoconsumo: 100% (parziale)'));
    });

    test('shows missing values as n.d. rather than zero', () {
      final text = buildProbeReport(
        day: _day,
        solar: [SiteEnergyReading(start: DateTime(2026, 12, 31, 12))],
        fox: null,
        secondMeter: null,
      );

      expect(text, contains('Produzione SolarEdge: n.d.'));
    });
  });
}
