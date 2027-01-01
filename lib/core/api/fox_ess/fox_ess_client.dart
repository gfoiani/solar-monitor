import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../api_exception.dart';
import '../http_guard.dart';
import 'fox_ess_models.dart';

const _service = ApiService.foxEss;
const _host = 'www.foxesscloud.com';
const _invalidKey = AuthApiException(_service, 'chiave API non valida o scaduta.');
const _authErrors = {41808, 41809};
const _rateLimitError = 40400;
const _maxDevices = 100;

// FoxESS allows one call a second for each endpoint; the rest is margin.
const _minInterval = Duration(milliseconds: 1100);

/// Read-only client for the official FoxESS Open API. The same key can change the
/// inverter settings, so this class must only ever call query endpoints.
final class FoxEssClient {
  FoxEssClient({
    required String apiKey,
    required this._client,
    DateTime Function()? now,
    Future<void> Function(Duration)? sleep,
  })  : _apiKey = _checkedKey(apiKey),
        _now = now ?? DateTime.now,
        _sleep = sleep ?? Future<void>.delayed;

  final String _apiKey;
  final http.Client _client;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _sleep;
  final Map<String, DateTime> _nextTurn = {};

  Future<List<FoxDevice>> devices() async {
    final result = await _query('/op/v0/device/list', {'currentPage': 1, 'pageSize': _maxDevices});
    final data = result is Map<String, dynamic> ? result['data'] : null;
    return List.unmodifiable(_objects(data).map(FoxDevice.fromJson).nonNulls);
  }

  Future<FoxDayReport> dayReport(String serial, DateTime day) async {
    final result = await _query('/op/v0/device/report/query', {
      'sn': serial,
      'year': day.year,
      'month': day.month,
      'day': day.day,
      'dimension': 'day',
      'variables': FoxDayReport.variables,
    });
    return FoxDayReport.fromJson(_objects(result));
  }

  /// Every reading of [variable] during [day], in the unit FoxESS uses (kW for power).
  /// Empty when the inverter does not have that variable.
  Future<List<double>> powerSamples(String serial, String variable, DateTime day) async {
    final begin = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final result = await _query('/op/v0/device/history/query', {
      'sn': serial,
      'variables': [variable],
      'begin': begin.millisecondsSinceEpoch,
      'end': end.millisecondsSinceEpoch - 1,
    });
    return List.unmodifiable([
      for (final device in _objects(result))
        for (final series in _objects(device['datas'] ?? const <Object>[]))
          if (series['variable'] == variable)
            for (final sample in _objects(series['data'] ?? const <Object>[]))
              if (sample['value'] case final num value) value.toDouble(),
    ]);
  }

  Future<Object?> _query(String path, Map<String, Object> body) async {
    await _waitTurn(path);
    final timestamp = '${_now().millisecondsSinceEpoch}';
    final request = http.Request('POST', Uri.https(_host, path))
      ..followRedirects = false
      ..headers.addAll({
        'content-type': 'application/json',
        'token': _apiKey,
        'timestamp': timestamp,
        'signature': _sign(path, timestamp),
        'lang': 'en',
      })
      ..body = jsonEncode(body);

    final response = await sendGuarded(_service, _client, request);
    checkStatus(_service, response, onDenied: _invalidKey);
    final json = decodeObject(_service, response);
    final error = json['errno'];
    if (error == 0) return json['result'];
    if (_authErrors.contains(error)) throw _invalidKey;
    if (error == _rateLimitError) throw const RateLimitApiException(_service);
    throw ResponseApiException(_service, 'errore del servizio (codice ${error is int ? error : 'assente'}).');
  }

  /// Books the next free turn before waiting, so parallel calls queue up.
  Future<void> _waitTurn(String path) async {
    final now = _now();
    final booked = _nextTurn[path];
    final turn = booked != null && booked.isAfter(now) ? booked : now;
    _nextTurn[path] = turn.add(_minInterval);
    if (turn.isAfter(now)) await _sleep(turn.difference(now));
  }

  // The raw string is deliberate: FoxESS signs the characters \r\n, not a line break.
  String _sign(String path, String timestamp) =>
      md5.convert(utf8.encode('$path' r'\r\n' '$_apiKey' r'\r\n' '$timestamp')).toString();

  static List<Map<String, dynamic>> _objects(Object? value) => value is List
      ? value.whereType<Map<String, dynamic>>().toList()
      : throw const ResponseApiException(_service, 'risposta non riconosciuta.');

  /// Printable ASCII only: for anything else `dart:io` throws an error that quotes the key.
  static String _checkedKey(String apiKey) {
    final key = apiKey.trim();
    if (RegExp(r'^[\x21-\x7E]+$').hasMatch(key)) return key;
    throw ArgumentError('The FoxESS API key is empty or malformed.');
  }
}
