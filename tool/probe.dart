import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_client.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_edge_client.dart';
import 'package:solar_monitor/core/config/dot_env.dart';
import 'package:solar_monitor/core/config/parse_day.dart';
import 'package:solar_monitor/core/data/cloud_plant_repository.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/diagnostics/probe_report.dart';
import 'package:solar_monitor/core/energy/period.dart';

/// Reads one day from both services and prints a comparison.
///
/// Usage: fvm dart run tool/probe.dart [YYYY-MM-DD]   (default: yesterday)
Future<void> main(List<String> args) async {
  final day = args.isEmpty ? _yesterday() : parseDay(args.first);
  final file = File('.env');
  if (day == null) return _fail('Data non valida. Esempio: 2026-12-31');
  if (!file.existsSync()) return _fail('Manca il file .env: copia .env.example e compilalo.');

  final env = parseDotEnv(file.readAsStringSync());
  final client = http.Client();
  try {
    final solar = _solarEdge(env, client);
    final fox = await _attempt('FoxESS', () => _foxEss(env, client));
    if (solar == null && fox == null) return _fail('Nessun dato letto.');

    // The same path as the app, without saving anything.
    final repository = CloudPlantRepository(
      solar: solar,
      solarId: '',
      battery: fox?.device,
      batteryId: '',
      store: InMemoryKeyValueStore(),
      now: DateTime.now,
    );
    final reading = await repository.period(Period.day(day));
    final capacity = await repository.batteryCapacity();
    for (final error in [reading.solar.error, reading.fox.error, capacity.error].nonNulls) {
      stderr.writeln('Lettura fallita: $error');
    }
    if (reading.solar.value == null && reading.fox.value == null) return _fail('Nessun dato letto.');
    final report = buildProbeReport(
      day: day,
      solar: reading.solar.value,
      fox: reading.fox.value,
      secondMeter: fox == null ? null : await _attempt('FoxESS, sensore CT2', () => fox.secondMeter(day)),
      batteryCapacity: capacity.value,
      total: reading.total,
    );
    stdout.writeln('\n$report');
  } finally {
    client.close();
  }
}

SolarEdgeClient? _solarEdge(Map<String, String> env, http.Client client) {
  final email = env['SOLAREDGE_EMAIL'] ?? '';
  final password = env['SOLAREDGE_PASSWORD'] ?? '';
  final siteId = env['SOLAREDGE_SITE_ID'] ?? '';
  if ([email, password, siteId].any((v) => v.isEmpty)) {
    stdout.writeln('SolarEdge: dati mancanti in .env, salto.');
    return null;
  }
  if (!SolarEdgeClient.isValidSiteId(siteId)) {
    stderr.writeln('SolarEdge: SOLAREDGE_SITE_ID deve essere un numero.');
    return null;
  }
  return SolarEdgeClient(email: email, password: password, siteId: siteId, client: client);
}

typedef _Fox = ({FoxEssDevice device, Future<List<double>> Function(DateTime day) secondMeter});

Future<_Fox?> _foxEss(Map<String, String> env, http.Client client) async {
  final apiKey = env['FOXESS_API_KEY'] ?? '';
  if (apiKey.isEmpty) {
    stdout.writeln('FoxESS: chiave mancante in .env, salto.');
    return null;
  }
  final fox = FoxEssClient(apiKey: apiKey, client: client);
  final serial = await _chooseDevice(fox, env['FOXESS_DEVICE_SN'] ?? '');
  if (serial == null) return null;
  return (
    device: FoxEssDevice(fox, serial),
    secondMeter: (DateTime day) => fox.powerSamples(serial, 'meterPower2', day),
  );
}

Future<String?> _chooseDevice(FoxEssClient fox, String configured) async {
  if (configured.isNotEmpty) return configured;
  final devices = await fox.devices();
  if (devices.length == 1) {
    stdout.writeln('FoxESS: trovato ${devices.single.model}.');
    return devices.single.serial;
  }
  stdout.writeln(
    devices.isEmpty
        ? 'FoxESS: nessun inverter in questo account.'
        : 'FoxESS: più inverter, scegline uno in FOXESS_DEVICE_SN:',
  );
  for (final device in devices) {
    stdout.writeln('  ${device.serial}  ${device.model}  batteria: ${device.hasBattery ? 'sì' : 'no'}');
  }
  return null;
}

/// Runs one read on its own, so that a failing service does not hide the other.
Future<T?> _attempt<T>(String label, Future<T?> Function() read) async {
  try {
    return await read();
  } on ApiException catch (e) {
    stderr.writeln('Lettura fallita ($label): ${e.message}');
  } on ArgumentError catch (e) {
    stderr.writeln('Configurazione non valida ($label): ${e.message}');
  }
  return null;
}

DateTime _yesterday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - 1);
}

void _fail(String message) {
  stderr.writeln(message);
  exitCode = 1;
}
