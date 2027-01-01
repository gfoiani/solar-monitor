import 'package:http/http.dart' as http;

import '../../energy/daylight.dart';
import '../../energy/period.dart';
import '../api_exception.dart';
import '../http_guard.dart';
import '../sources.dart';
import 'rejection_memory.dart';
import 'site_energy_reading.dart';
import 'solar_edge_login.dart';

const _service = ApiService.solarEdge;
const _sessionLifetime = Duration(hours: 1);

// How long to leave alone a login or a page that failed in a way time rarely fixes.
const _pauseAfterFailure = Duration(minutes: 30);

// Long enough not to send the password at every refresh, short enough for a weak signal.
const _pauseAfterLostAnswer = Duration(minutes: 5);
const _denied = AuthApiException(_service, 'l\'account non può leggere questo impianto.');
const _measurementTypes = [
  'production',
  'consumption',
  'import',
  'export',
  'production-distribution-without-storage',
  'consumption-distribution-without-storage',
];

/// Reads a plant from the SolarEdge monitoring website, signing in when needed.
final class SolarEdgeClient implements SolarSource {
  SolarEdgeClient({
    required String email,
    required String password,
    required String siteId,
    required http.Client client,
    this._rejectionMemory,
    DateTime Function()? now,
  })  : _siteId = _checkedSiteId(siteId),
        _client = client,
        _login = SolarEdgeLogin(email: email, password: password, client: client),
        _now = now ?? DateTime.now;

  final String _siteId;
  final http.Client _client;
  final SolarEdgeLogin _login;
  final DateTime Function() _now;
  final RejectionMemory? _rejectionMemory;

  SolarEdgeSession? _session;
  Future<SolarEdgeSession>? _pendingLogin;
  AuthApiException? _rejection;
  ({ApiException error, DateTime until})? _loginPause;
  final Map<String, DateTime> _deniedUntil = {};

  /// Energy of [period], step by step. Without a SolarEdge meter only production is known.
  @override
  Future<List<SiteEnergyReading>> energy(Period period) async {
    final (endpoint, unit) = switch (period.kind) {
      PeriodKind.day => ('power', 'hours'),
      PeriodKind.week || PeriodKind.month => ('energy', 'days'),
      PeriodKind.year => ('energy', 'months'),
    };
    final now = _now();
    final lastDay = DateTime(period.end.year, period.end.month, period.end.day - 1);
    final json = await _get('/services/dashboard/$endpoint/sites/$_siteId', {
      'chart-time-unit': unit,
      'start-date': _isoDate(period.start),
      'end-date': _isoDate(period.isOngoing(now) ? now : lastDay),
      'measurement-types': _measurementTypes,
    });
    // The energy endpoint nests the same list under "chart".
    final measurements = switch (json) {
      {'measurements': final List<dynamic> list} => list,
      {'chart': {'measurements': final List<dynamic> list}} => list,
      _ => throw const ResponseApiException(_service, 'risposta non riconosciuta.'),
    };
    return List.unmodifiable(
      measurements
          .whereType<Map<String, dynamic>>()
          .map(SiteEnergyReading.fromMeasurement)
          .nonNulls
          .map((r) => period.kind == PeriodKind.day ? r.withSleepAsZero : r),
    );
  }

  @override
  Future<double?> livePower() async {
    final json = await _get('/services/dashboard/live-power/sites/$_siteId', const {});
    return switch (json['currentAcPower']) {
      final num watts => watts / 1000,
      _ => isDarkHour(_now()) ? 0 : null,
    };
  }

  Future<Map<String, dynamic>> _get(String path, Map<String, Object> query) async {
    if (_deniedUntil[path]?.isAfter(_now()) ?? false) throw _denied;

    final url = Uri.https(monitoringHost, path, query);
    final session = await _ensureSession();
    final first = await _send(url, session);
    if (!_isRejected(first)) return _read(first);

    // The session may have expired early. If a new one is refused too, the page itself is
    // off limits, and asking again would mean one more login each time.
    if (identical(_session, session)) _session = null;
    final second = await _send(url, await _ensureSession());
    if (_isRejected(second)) _deniedUntil[path] = _now().add(_pauseAfterFailure);
    return _read(second);
  }

  static bool _isRejected(http.Response response) => response.statusCode == 401 || response.statusCode == 403;

  static Map<String, dynamic> _read(http.Response response) {
    checkStatus(_service, response, onDenied: _denied);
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
  ///
  /// After a wrong password this client stays closed, also at the next start of the app:
  /// trying again could lock the account. After an unexpected answer, or one that got lost
  /// once the password was sent, it waits. Without a network it can try again at once.
  Future<SolarEdgeSession> _ensureSession() async {
    final now = _now();
    final current = _session;
    if (current != null && now.difference(current.startedAt) < _sessionLifetime) return current;
    if (_rejection case final rejection?) throw rejection;
    if (_loginPause case (:final error, :final until) when until.isAfter(now)) throw error;
    return _pendingLogin ??= _signIn().whenComplete(() => _pendingLogin = null);
  }

  Future<SolarEdgeSession> _signIn() async {
    var isPasswordSent = false;
    try {
      if (await _rejectionMemory?.isRejected() ?? false) throw refusedBefore;
      return _session = await _login.signIn(_now(), onPasswordSent: () => isPasswordSent = true);
    } on AuthApiException {
      _rejection = refusedBefore;
      if (isPasswordSent) await _rejectionMemory?.remember();
      rethrow;
    } on NetworkApiException catch (e) {
      if (isPasswordSent) _loginPause = (error: e, until: _now().add(_pauseAfterLostAnswer));
      rethrow;
    } on ApiException catch (e) {
      _loginPause = (error: e, until: _now().add(_pauseAfterFailure));
      rethrow;
    }
  }

  static bool isValidSiteId(String siteId) => RegExp(r'^\d+$').hasMatch(siteId);

  static String _checkedSiteId(String siteId) {
    if (isValidSiteId(siteId)) return siteId;
    throw ArgumentError('The SolarEdge site id must be a number.');
  }

  static String _isoDate(DateTime day) =>
      '${day.year}-${'${day.month}'.padLeft(2, '0')}-${'${day.day}'.padLeft(2, '0')}';
}
