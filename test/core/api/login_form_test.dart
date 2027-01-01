import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/solar_edge/login_form.dart';

import '../../fixtures.dart';

void main() {
  final page = Uri.parse('https://login.solaredge.com/login?client_id=abc');

  test('picks the password form, not the corporate sign-in one', () {
    final form = LoginForm.parse(loginPageHtml, pageUrl: page);

    expect(form?.action.path, '/login');
    expect(form?.fields['csrf'], 'token&1');
  });

  test('resolves the action and decodes HTML entities in it', () {
    final form = LoginForm.parse(loginPageHtml, pageUrl: page);

    expect(form?.action.host, 'login.solaredge.com');
    expect(form?.action.queryParameters, {'client_id': 'abc', 'response_type': 'code'});
  });

  test('fills in the credentials and keeps the hidden fields', () {
    final form = LoginForm.parse(loginPageHtml, pageUrl: page);

    expect(form?.fill(username: 'me@example.com', password: 'p&ss'), {
      'csrf': 'token&1',
      'username': 'me@example.com',
      'password': 'p&ss',
      'cognitoAsfData': '',
    });
  });

  test('returns null when the page has no password form', () {
    expect(LoginForm.parse('<html><form action="/x"></form></html>', pageUrl: page), isNull);
  });
}
