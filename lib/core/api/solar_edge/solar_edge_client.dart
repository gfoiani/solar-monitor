import 'package:http/http.dart' as http;

import '../api_exception.dart';
import '../http_guard.dart';
import 'site_energy_hour.dart';
import 'solar_edge_login.dart';

const _service = ApiService.solarEdge;
const _sessionLifetime = Duration(hours: 1);
const _measurementTypes = [
  'production',
  'consumption',
  'import',
  'export',
  'production-distribution-without-storage',
  'consumption-distribution-without-storage',
];

/// Reads a plant from the SolarEdge monitoring website, signing in when needed.
final class SolarEdgeClient {
  SolarEdgeClient({
    required String email,
    required String password,
    required String siteId,
    required http.Client client,
    DateTime Function()? now,
  })  : _siteId = _checkedSiteId(siteId),
        _client = client,
        _login = SolarEdgeLogin(email: email, password: password, client: client),
        _now = now ?? DateTime.now;

  final String _siteId;
  final http.Client _client;
  final SolarEdgeLogin _login;
  final DateTime Function() _now;

  SolarEdgeSession? _session;
  Future<SolarEdgeSession>? _pendingLogin;

  /// Energy of [day], hour by hour. Without a SolarEdge meter only production is known.
  Future<List<SiteEnergyHour>> hourlyEnergy(DateTime day) async {
    final date = _isoDate(day);
    final json = await _get('/services/dashboard/power/sites/$_siteId', {
      'chart-time-unit': 'hours',
      'start-date': date,
      'end-date': date,
      'measurement-types': _measurementTypes,
    });
    final measurements = json['measurements'];
    if (measurements is! List) {
      throw const ResponseApiException(_service, 'risposta non riconosciuta.');
    }
    return List.unmodifiable(
      measurements.whereType<Map<String, dynamic>>().map(SiteEnergyHour.fromPowerJson).nonNulls,
    );
  }

  Future<Map<String, dynamic>> _get(String path, Map<String, Object> query) async {
    final url = Uri.https(monitoringHost, path, query);
    final session = await _ensureSession();
    final first = await _send(url, session);
    final isRejected = first.statusCode == 401 || first.statusCode == 403;
    if (isRejected && identical(_session, session)) _session = null;

    final response = isRejected ? await _send(url, await _ensureSession()) : first;
    checkStatus(
      _service,
      response,
      onDenied: const AuthApiException(_service, 'l\'account non può leggere questo impianto.'),
    );
    return decodeObject(_service, response);
  }

  Future<http.Response> _send(Uri url, SolarEdgeSession session) {
    final csrfToken = session.cookies.valueFor(url, 'CSRF-TOKEN');
    final request = http.Request('GET', url)
      ..headers['accept'] = 'application/json'
      ..headers['authorization'] = 'Bearer ${session.accessToken}';
    if (csrfToken != null) request.headers['x-csrf-token'] = csrfToken;
    return sendWithCookies(_client, request, session.cookies);
  }

  /// Parallel callers share one login.
  Future<SolarEdgeSession> _ensureSession() {
    final current = _session;
    if (current != null && _now().difference(current.startedAt) < _sessionLifetime) {
      return Future.value(current);
    }
    return _pendingLogin ??= _signIn();
  }

  Future<SolarEdgeSession> _signIn() async {
    try {
      return _session = await _login.signIn(_now());
    } finally {
      _pendingLogin = null;
    }
  }

  static String _checkedSiteId(String siteId) {
    if (RegExp(r'^\d+$').hasMatch(siteId)) return siteId;
    throw ArgumentError('The SolarEdge site id must be a number.');
  }

  static String _isoDate(DateTime day) =>
      '${day.year}-${'${day.month}'.padLeft(2, '0')}-${'${day.day}'.padLeft(2, '0')}';
}
