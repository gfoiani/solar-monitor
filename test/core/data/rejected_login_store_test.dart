import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:solar_monitor/account_actions.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_edge_client.dart';
import 'package:solar_monitor/core/data/app_settings.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/rejected_login_store.dart';
import 'package:solar_monitor/core/energy/period.dart';
import 'package:solar_monitor/providers.dart';

import '../api/solar_edge_client_test.dart' show FakeSolarEdge;

const _account = SolarEdgeAccount(email: 'me@example.com', password: 'old', siteId: '1234');
const _newPassword = SolarEdgeAccount(email: 'me@example.com', password: 'new', siteId: '1234');

void main() {
  final day = Period.day(DateTime(2026, 12, 31));
  late InMemoryKeyValueStore store;
  late FakeSolarEdge server;

  setUp(() {
    store = InMemoryKeyValueStore();
    server = FakeSolarEdge(acceptLogin: false);
  });

  /// As after Android closed the app: nothing is left but the store.
  Future<void> startAndRead(SolarEdgeAccount account) => expectLater(
        SolarEdgeClient(
          email: account.email,
          password: account.password,
          siteId: account.siteId,
          client: MockClient(server.handle),
          rejectionMemory: RejectedLoginStore(store, account),
        ).energy(day),
        throwsA(isA<AuthApiException>()),
      );

  int passwordsSent() => server.requests.where((r) => r.method == 'POST').length;

  test('a refused password is not sent again when the app restarts', () async {
    await startAndRead(_account);
    await startAndRead(_account);
    await startAndRead(_account);

    expect(passwordsSent(), 1);
  });

  test('a new password gets its chance', () async {
    await startAndRead(_account);
    await startAndRead(_newPassword);

    expect(passwordsSent(), 2);
  });

  test('confirming the accounts forgets the refusal', () async {
    await startAndRead(_account);
    final container = ProviderContainer(
      overrides: [
        secureStoreProvider.overrideWithValue(store),
        cacheStoreProvider.overrideWithValue(InMemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(accountActionsProvider).save(const AppSettings(solarEdge: _account));

    expect(await RejectedLoginStore(store, _account).isRejected(), isFalse);
  });

  test('the password is not written in clear', () async {
    await RejectedLoginStore(store, const SolarEdgeAccount(email: 'a', password: 'S3cret', siteId: '1')).remember();

    final saved = await Future.wait(store.keys.map(store.read));
    expect('$saved', isNot(contains('S3cret')));
  });

  test('a remembered refusal says where to fix it', () async {
    await startAndRead(_account);

    await expectLater(
      SolarEdgeClient(
        email: _account.email,
        password: _account.password,
        siteId: _account.siteId,
        client: MockClient(server.handle),
        rejectionMemory: RejectedLoginStore(store, _account),
      ).energy(day),
      throwsA(isA<AuthApiException>().having((e) => '$e', 'text', contains('Impostazioni'))),
    );
  });
}
