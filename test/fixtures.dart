import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:solar_monitor/core/api/fox_ess/fox_ess_models.dart';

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

/// A report with the same value in every bucket, apart from the [unknown] ones.
FoxReport foxReport({
  int length = 24,
  double gridImport = 0,
  double gridExport = 0,
  double charge = 0,
  double discharge = 0,
  double load = 0,
  Set<int> unknown = const {},
}) {
  List<double?> fill(double value) => [
        for (var i = 0; i < length; i++) unknown.contains(i) ? null : value,
      ];
  return FoxReport(
    gridImport: fill(gridImport),
    gridExport: fill(gridExport),
    batteryCharge: fill(charge),
    batteryDischarge: fill(discharge),
    load: fill(load),
    production: fill(0),
  );
}
