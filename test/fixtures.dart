import 'dart:convert';

import 'package:http/http.dart' as http;

/// Same shape as the real page: two forms with the same id, and only one takes a password.
const loginPageHtml = '''
<html><body>
<form method="post" action="/login/oidc?client_id=abc" id="primary-form">
  <input type="hidden" name="csrf" value="other"/>
  <input name="idpEmail" type="text" value=""/>
</form>
<form method="post" action="/login?client_id=abc&amp;response_type=code" id="primary-form">
  <input type="hidden" name="csrf" value="token&amp;1"/>
  <input name="username" type="email" value=""/>
  <input name="password" type="password" value=""/>
  <input type="hidden" name="cognitoAsfData" value=""/>
</form>
</body></html>
''';

http.Response jsonResponse(Object? body, {int status = 200, Map<String, String> headers = const {}}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8', ...headers},
    );
