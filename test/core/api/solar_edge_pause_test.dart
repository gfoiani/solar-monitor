import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_edge_client.dart';
import 'package:solar_monitor/core/energy/period.dart';

import 'solar_edge_client_test.dart' show FakeSolarEdge;

/// The password must never be sent again and again by itself: it can lock the account.
void main() {
  final day = Period.day(DateTime(2026, 12, 31));
  late DateTime now;
  late FakeSolarEdge server;
  late int passwords;

  setUp(() {
    now = DateTime(2027, 1, 1, 10);
    server = FakeSolarEdge();
    passwords = 0;
  });

  SolarEdgeClient clientWith(http.Response? Function(http.Request request) intercept) => SolarEdgeClient(
        email: 'me@example.com',
        password: 'pw',
        siteId: '1234',
        now: () => now,
        client: MockClient((r) async {
          if (r.method == 'POST' && r.url.path == '/login') passwords++;
          return intercept(r) ?? await server.handle(r);
        }),
      );

  test('waits a little when the network drops after the password was sent', () async {
    var isOffline = true;
    final client = clientWith(
      (r) => isOffline && r.url.path == '/oauth2/token' ? throw http.ClientException('dropped') : null,
    );

    await expectLater(client.energy(day), throwsA(isA<NetworkApiException>()));
    now = now.add(const Duration(minutes: 2));
    await expectLater(client.energy(day), throwsA(isA<NetworkApiException>()));
    expect(passwords, 1);

    isOffline = false;
    now = now.add(const Duration(minutes: 4));
    expect(await client.energy(day), isNotEmpty);
    expect(passwords, 2);
  });

  test('a page that is not valid text counts as an answer it does not understand', () async {
    final client = clientWith(
      (r) => r.method == 'POST' && r.url.path == '/login'
          ? http.Response.bytes([0xff, 0xfe], 200, headers: {'content-type': 'text/html; charset=utf-8'})
          : null,
    );

    await expectLater(client.energy(day), throwsA(isA<ResponseApiException>()));
    await expectLater(client.energy(day), throwsA(isA<ResponseApiException>()));

    expect(passwords, 1);
  });

  test('a site that refuses to answer is not a wrong password', () async {
    final client = clientWith((r) => r.method == 'POST' ? http.Response('Forbidden', 403) : null);

    await expectLater(client.energy(day), throwsA(isA<ResponseApiException>()));
  });
}
