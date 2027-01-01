import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_edge_client.dart';

import '../../fixtures.dart';

const _password = 'S3cret&pass';
final _day = DateTime(2026, 12, 31);

/// Plays the part of the SolarEdge login and monitoring hosts.
class FakeSolarEdge {
  FakeSolarEdge({this.onPower, this.loginAction, this.acceptLogin = true});

  final http.Response Function(http.Request request, int call)? onPower;
  final String? loginAction;
  final bool acceptLogin;
  final List<http.Request> requests = [];

  int count(String path) => requests.where((r) => r.url.path == path).length;
  http.Request last(String path) => requests.lastWhere((r) => r.url.path == path);

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    return switch ((request.method, request.url.path)) {
      ('GET', '/oauth2/authorize') => http.Response('', 302, headers: {
          'location': '/login?client_id=abc',
          'set-cookie': 'XSRF-TOKEN=x1; Path=/; Secure,csrf-state=""; '
              'Expires=Thu, 01 Jan 1970 00:00:00 GMT; Path=/',
        }),
      ('GET', '/login') => http.Response(
          loginAction == null
              ? loginPageHtml
              : loginPageHtml.replaceAll('/login?client_id=abc&amp;response_type=code', loginAction!),
          200,
        ),
      ('POST', '/login') when acceptLogin => http.Response('', 302, headers: {
          'location': 'https://monitoring.solaredge.com/mfe/auth/callback?code=the-code',
        }),
      ('POST', '/login') => http.Response(loginPageHtml, 200),
      ('POST', '/oauth2/token') => jsonResponse({'access_token': 'bearer-1', 'refresh_token': 'r'}),
      ('POST', '/services/auth/token') =>
        jsonResponse({}, headers: {'set-cookie': 'CSRF-TOKEN=c1; Path=/; Secure'}),
      ('GET', '/services/dashboard/power/sites/1234') =>
        onPower?.call(request, count(request.url.path)) ?? _powerResponse(),
      _ => http.Response('unexpected ${request.method} ${request.url.path}', 404),
    };
  }

  SolarEdgeClient client({DateTime Function()? now}) => SolarEdgeClient(
        email: 'me@example.com',
        password: _password,
        siteId: '1234',
        client: MockClient(handle),
        now: now,
      );
}

http.Response _powerResponse() => jsonResponse({
      'measurements': [
        {'measurementTime': '2026-12-31T11:00:00+01:00', 'production': 1500, 'consumption': null},
        {'measurementTime': '2026-12-31T12:00:00+01:00', 'production': null},
        {'measurementTime': '2026-12-31T13:00:00+01:00', 'production': 0, 'import': 250.0, 'export': 0},
      ],
    });

Matcher _throws<T extends ApiException>() => throwsA(
      isA<T>().having((e) => e.toString(), 'text', isNot(contains(_password))),
    );

void main() {
  test('logs in and returns hourly energy in kWh', () async {
    final server = FakeSolarEdge();

    final hours = await server.client().hourlyEnergy(_day);

    expect(hours.map((h) => h.start), [
      DateTime(2026, 12, 31, 11),
      DateTime(2026, 12, 31, 12),
      DateTime(2026, 12, 31, 13),
    ]);
    expect(hours.first.production, 1.5);
    expect(hours.last.gridImport, 0.25);
  });

  test('keeps missing values null and real zeros as zero', () async {
    final hours = await FakeSolarEdge().client().hourlyEnergy(_day);

    expect(hours[1].production, isNull);
    expect(hours[2].production, 0);
    expect(hours[0].consumption, isNull);
  });

  test('asks for the requested day at hourly resolution', () async {
    final server = FakeSolarEdge();

    await server.client().hourlyEnergy(_day);

    final query = server.last('/services/dashboard/power/sites/1234').url.queryParametersAll;
    expect(query['start-date'], ['2026-12-31']);
    expect(query['end-date'], ['2026-12-31']);
    expect(query['chart-time-unit'], ['hours']);
    expect(query['measurement-types'], containsAll(['production', 'consumption', 'import', 'export']));
  });

  test('sends the credentials once, in the body, with cookies and hidden fields', () async {
    final server = FakeSolarEdge();

    await server.client().hourlyEnergy(_day);

    final post = server.last('/login');
    expect(post.method, 'POST');
    expect(post.bodyFields, containsPair('username', 'me@example.com'));
    expect(post.bodyFields, containsPair('password', _password));
    expect(post.bodyFields, containsPair('csrf', 'token&1'));
    expect(post.headers['cookie'], 'XSRF-TOKEN=x1');
    final others = server.requests.where((r) => r != post);
    expect(others.any((r) => r.body.contains('S3cret') || '${r.url}'.contains('S3cret')), isFalse);
  });

  test('proves the PKCE challenge when it exchanges the code', () async {
    final server = FakeSolarEdge();

    await server.client().hourlyEnergy(_day);

    final challenge = server.last('/oauth2/authorize').url.queryParameters['code_challenge'];
    final token = server.last('/oauth2/token').bodyFields;
    final digest = sha256.convert(ascii.encode(token['code_verifier']!)).bytes;
    expect(base64Url.encode(digest).replaceAll('=', ''), challenge);
    expect(token['code'], 'the-code');
  });

  test('sends the bearer and CSRF tokens with data requests', () async {
    final server = FakeSolarEdge();

    await server.client().hourlyEnergy(_day);

    final headers = server.last('/services/dashboard/power/sites/1234').headers;
    expect(headers['authorization'], 'Bearer bearer-1');
    expect(headers['x-csrf-token'], 'c1');
  });

  test('reuses the session for later calls', () async {
    final server = FakeSolarEdge();
    final client = server.client();

    await client.hourlyEnergy(_day);
    await client.hourlyEnergy(_day);

    expect(server.count('/oauth2/token'), 1);
  });

  test('logs in only once for parallel calls', () async {
    final server = FakeSolarEdge();
    final client = server.client();

    await Future.wait([client.hourlyEnergy(_day), client.hourlyEnergy(_day)]);

    expect(server.count('/oauth2/token'), 1);
  });

  test('logs in again when the session is an hour old', () async {
    var now = DateTime(2027, 1, 1, 10);
    final server = FakeSolarEdge();
    final client = server.client(now: () => now);

    await client.hourlyEnergy(_day);
    now = now.add(const Duration(minutes: 61));
    await client.hourlyEnergy(_day);

    expect(server.count('/oauth2/token'), 2);
  });

  test('logs in again once when the server rejects the session', () async {
    final server = FakeSolarEdge(
      onPower: (_, call) => call == 1 ? http.Response('', 401) : _powerResponse(),
    );

    final hours = await server.client().hourlyEnergy(_day);

    expect(hours, hasLength(3));
    expect(server.count('/oauth2/token'), 2);
  });

  test('gives up after one new login, without looping', () async {
    final server = FakeSolarEdge(onPower: (_, _) => http.Response('', 403));

    await expectLater(server.client().hourlyEnergy(_day), _throws<AuthApiException>());

    expect(server.count('/oauth2/token'), 2);
  });

  test('reports wrong credentials', () async {
    final server = FakeSolarEdge(acceptLogin: false);

    await expectLater(server.client().hourlyEnergy(_day), _throws<AuthApiException>());

    expect(server.count('/login'), 2, reason: 'one page load and one attempt, no retries');
  });

  test('posts the password to the login host only', () async {
    for (final action in [
      'https://evil.example/login',
      'https://solaredge.com.evil.example/login',
      'http://login.solaredge.com/login',
      'https://other.solaredge.com/login',
    ]) {
      final server = FakeSolarEdge(loginAction: action);

      await expectLater(server.client().hourlyEnergy(_day), _throws<ResponseApiException>());

      expect(server.requests.where((r) => r.method == 'POST'), isEmpty, reason: action);
    }
  });

  test('reports a changed login page as such, not as a wrong password', () async {
    final client = SolarEdgeClient(
      email: 'me@example.com',
      password: _password,
      siteId: '1234',
      client: MockClient((_) async => http.Response('<html></html>', 200)),
    );

    await expectLater(client.hourlyEnergy(_day), _throws<ResponseApiException>());
  });

  test('tells an extra verification step apart from a wrong password', () async {
    final server = FakeSolarEdge();
    final client = SolarEdgeClient(
      email: 'me@example.com',
      password: _password,
      siteId: '1234',
      client: MockClient(
        (r) async => r.method == 'POST' ? http.Response('<form action="/mfa"></form>', 200) : server.handle(r),
      ),
    );

    await expectLater(client.hourlyEnergy(_day), _throws<ResponseApiException>());
  });

  test('does not blame the password when the login page itself is refused', () async {
    final client = SolarEdgeClient(
      email: 'me@example.com',
      password: _password,
      siteId: '1234',
      client: MockClient((_) async => http.Response('', 403)),
    );

    await expectLater(client.hourlyEnergy(_day), _throws<ResponseApiException>());
  });

  test('stops on a redirect loop', () async {
    final client = SolarEdgeClient(
      email: 'me@example.com',
      password: _password,
      siteId: '1234',
      client: MockClient((_) async => http.Response('', 302, headers: {'location': '/again'})),
    );

    await expectLater(client.hourlyEnergy(_day), _throws<ResponseApiException>());
  });

  test('maps rate limits, server errors, bad JSON and network failures', () async {
    Future<void> expectFailure(http.Response Function() power, Matcher matcher) => expectLater(
          FakeSolarEdge(onPower: (_, _) => power()).client().hourlyEnergy(_day),
          matcher,
        );

    await expectFailure(() => http.Response('', 429), _throws<RateLimitApiException>());
    await expectFailure(() => http.Response('', 500), _throws<ResponseApiException>());
    await expectFailure(() => http.Response('<html>', 200), _throws<ResponseApiException>());
    await expectFailure(() => jsonResponse({'other': 1}), _throws<ResponseApiException>());
    await expectFailure(() => throw http.ClientException('offline'), _throws<NetworkApiException>());
  });

  test('recovers after a failed login', () async {
    var offline = true;
    final server = FakeSolarEdge();
    final client = SolarEdgeClient(
      email: 'me@example.com',
      password: _password,
      siteId: '1234',
      client: MockClient((r) => offline ? throw http.ClientException('offline') : server.handle(r)),
    );

    await expectLater(client.hourlyEnergy(_day), _throws<NetworkApiException>());
    offline = false;

    expect(await client.hourlyEnergy(_day), hasLength(3));
  });

  test('rejects a site id that is not a number', () {
    expect(
      () => SolarEdgeClient(
        email: 'a',
        password: 'b',
        siteId: '12/../3',
        client: MockClient((_) async => http.Response('', 200)),
      ),
      throwsArgumentError,
    );
  });
}
