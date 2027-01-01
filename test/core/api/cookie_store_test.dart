import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/solar_edge/cookie_store.dart';

void main() {
  final login = Uri.parse('https://login.solaredge.com/login');
  final monitoring = Uri.parse('https://monitoring.solaredge.com/services/x');

  test('sends a host-only cookie back to its own host only', () {
    final store = const CookieStore().withResponse(login, ['a=1; Path=/; Secure; HttpOnly']);

    expect(store.headerFor(login), 'a=1');
    expect(store.headerFor(monitoring), isNull);
  });

  test('shares a parent-domain cookie with subdomains', () {
    final store = const CookieStore().withResponse(login, ['a=1; Domain=.solaredge.com; Path=/']);

    expect(store.headerFor(monitoring), 'a=1');
  });

  test('ignores a cookie set for an unrelated domain', () {
    final store = const CookieStore().withResponse(login, ['a=1; Domain=example.com; Path=/']);

    expect(store.headerFor(login), isNull);
    expect(store.headerFor(Uri.parse('https://example.com/')), isNull);
  });

  test('replaces a cookie with the same name and drops an expired one', () {
    final first = const CookieStore().withResponse(login, ['a=1; Path=/', 'b=1; Path=/']);
    final second = first.withResponse(login, ['a=2; Path=/', 'b=; Path=/; Max-Age=0']);

    expect(second.headerFor(login), 'a=2');
    expect(first.headerFor(login), 'a=1; b=1', reason: 'the original store is unchanged');
  });

  test('honours the cookie path', () {
    final store = const CookieStore().withResponse(login, ['a=1; Path=/login']);

    expect(store.headerFor(login), 'a=1');
    expect(store.headerFor(Uri.parse('https://login.solaredge.com/loginx')), isNull);
  });

  test('skips malformed cookies instead of failing the login', () {
    final store = const CookieStore().withResponse(login, ['', 'no-equals', 'ok=1; Path=/']);

    expect(store.headerFor(login), 'ok=1');
  });

  test('finds a value by name for a url', () {
    final store = const CookieStore().withResponse(monitoring, ['CSRF-TOKEN=t; Path=/']);

    expect(store.valueFor(monitoring, 'CSRF-TOKEN'), 't');
    expect(store.valueFor(login, 'CSRF-TOKEN'), isNull);
  });
}
