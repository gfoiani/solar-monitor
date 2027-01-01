import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api_exception.dart';
import '../http_guard.dart';
import 'cookie_store.dart';
import 'login_form.dart';
import 'pkce.dart';

const _service = ApiService.solarEdge;
const _maxRedirects = 10;

// What may come with the login form shown again.
const _rejectionStatuses = {400, 401};

// The public client id of the SolarEdge website itself; it is not a secret.
const _clientId = 'ugfnsujd3384sshcjehaphlh3';
const _loginHost = 'login.solaredge.com';
const _callbackPath = '/mfe/auth/callback';
const monitoringHost = 'monitoring.solaredge.com';
const _redirectUri = 'https://$monitoringHost$_callbackPath';

const _unexpectedPage = ResponseApiException(
  _service,
  'la pagina di accesso è cambiata o richiede una verifica aggiuntiva: serve aggiornare l\'app.',
);

const _wrongCredentials = AuthApiException(_service, 'email o password non corrette.');

/// For every attempt after a refusal: nothing is sent any more, so say how to go on.
const refusedBefore = AuthApiException(
  _service,
  'accesso già rifiutato. Controlla email e password in Impostazioni, Collegamenti, e salva per riprovare.',
);
const _refused = ResponseApiException(_service, 'accesso rifiutato dal servizio, riprova più tardi.');

final class SolarEdgeSession {
  const SolarEdgeSession({required this.accessToken, required this.cookies, required this.startedAt});

  final String accessToken;
  final CookieStore cookies;
  final DateTime startedAt;

  SolarEdgeSession withCookies(CookieStore cookies) =>
      SolarEdgeSession(accessToken: accessToken, cookies: cookies, startedAt: startedAt);
}

/// Signs in the way the SolarEdge website does. This is not an official API: the flow
/// follows github.com/Solarlibs/solaredge-web (Apache-2.0).
final class SolarEdgeLogin {
  const SolarEdgeLogin({
    required this._email,
    required this._password,
    required this._client,
  });

  final String _email;
  final String _password;
  final http.Client _client;

  /// Calls [onPasswordSent] just before the password leaves the phone: from then on a failure
  /// does not tell whether the service received it.
  Future<SolarEdgeSession> signIn(DateTime now, {required void Function() onPasswordSent}) async {
    final pkce = Pkce.generate();
    final authorize = Uri.https(_loginHost, '/oauth2/authorize', {
      'client_id': _clientId,
      'response_type': 'code',
      'redirect_uri': _redirectUri,
      'code_challenge': pkce.challenge,
      'code_challenge_method': 'S256',
    });

    final loginPage = await _follow(http.Request('GET', authorize), const CookieStore());
    final authorized = loginPage.code == null ? await _submitCredentials(loginPage, onPasswordSent) : loginPage;
    final code = authorized.code;
    if (code == null) throw _unexpectedPage;

    return _openSession(code: code, verifier: pkce.verifier, cookies: authorized.cookies, now: now);
  }

  Future<_Hop> _submitCredentials(_Hop page, void Function() onPasswordSent) async {
    final form = LoginForm.parse(page.body, pageUrl: page.url);
    if (form == null || form.action.host != _loginHost) throw _unexpectedPage;

    final request = http.Request('POST', form.action)
      ..bodyFields = form.fill(username: _email, password: _password);
    onPasswordSent();
    final result = await _follow(request, page.cookies, acceptsRejection: true);
    if (result.code != null) return result;

    // Showing the same form again, with status 400, is how the page says that the
    // credentials are wrong. A bare refusal is not: a filter in front of the site does that.
    throw LoginForm.parse(result.body, pageUrl: result.url) == null
        ? _unexpectedPage
        : _wrongCredentials;
  }

  Future<SolarEdgeSession> _openSession({
    required String code,
    required String verifier,
    required CookieStore cookies,
    required DateTime now,
  }) async {
    final tokenResponse = await _post(
      http.Request('POST', Uri.https(_loginHost, '/oauth2/token'))
        ..bodyFields = {
          'grant_type': 'authorization_code',
          'client_id': _clientId,
          'redirect_uri': _redirectUri,
          'code': code,
          'code_verifier': verifier,
        },
      cookies,
    );
    final tokens = decodeObject(_service, tokenResponse);
    final accessToken = tokens['access_token'];
    if (accessToken is! String || accessToken.isEmpty) throw _unexpectedPage;

    final exchange = Uri.https(monitoringHost, '/services/auth/token', {'legacy': 'false'});
    final sessionResponse = await _post(
      http.Request('POST', exchange)
        ..headers['authorization'] = 'Bearer $accessToken'
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(tokens),
      cookies,
    );
    return SolarEdgeSession(
      accessToken: accessToken,
      cookies: cookies.withResponse(exchange, setCookies(sessionResponse)),
      startedAt: now,
    );
  }

  Future<http.Response> _post(http.Request request, CookieStore cookies) async {
    final response = await sendWithCookies(_client, request, cookies);
    checkStatus(_service, response, onDenied: _refused);
    return response;
  }

  /// Follows redirects by hand, to collect cookies and to stop at the callback, whose
  /// address carries the authorization code.
  Future<_Hop> _follow(http.Request first, CookieStore initial, {bool acceptsRejection = false}) async {
    var request = first;
    var cookies = initial;
    for (var i = 0; i < _maxRedirects; i++) {
      final response = await sendWithCookies(_client, request, cookies);
      cookies = cookies.withResponse(request.url, setCookies(response));

      final location = response.headers['location'];
      final isRedirect = response.statusCode >= 300 && response.statusCode < 400 && location != null;
      if (!isRedirect) {
        final isRejection = acceptsRejection && _rejectionStatuses.contains(response.statusCode);
        if (!isRejection) checkStatus(_service, response, onDenied: _refused);
        // `response.body` would throw on a page that is not valid text.
        final body = utf8.decode(response.bodyBytes, allowMalformed: true);
        return _Hop(url: request.url, cookies: cookies, body: body);
      }

      final parsed = Uri.tryParse(location);
      if (parsed == null) throw _unexpectedPage;
      final target = request.url.resolveUri(parsed);
      if (target.host == monitoringHost && target.path == _callbackPath) {
        return _Hop(url: target, cookies: cookies, code: target.queryParameters['code']);
      }
      request = http.Request('GET', target);
    }
    throw _unexpectedPage;
  }
}

/// Sends [request] to SolarEdge only, over HTTPS only, without following redirects.
Future<http.Response> sendWithCookies(http.Client client, http.Request request, CookieStore cookies) {
  final url = request.url;
  final isSolarEdge = url.host == 'solaredge.com' || url.host.endsWith('.solaredge.com');
  if (url.scheme != 'https' || !isSolarEdge) throw _unexpectedPage;

  request.followRedirects = false;
  final cookieHeader = cookies.headerFor(url);
  if (cookieHeader != null) request.headers['cookie'] = cookieHeader;
  return sendGuarded(_service, client, request);
}

List<String> setCookies(http.Response response) => response.headersSplitValues['set-cookie'] ?? const [];

final class _Hop {
  const _Hop({required this.url, required this.cookies, this.body = '', this.code});

  final Uri url;
  final CookieStore cookies;
  final String body;
  final String? code;
}
