import 'package:html/parser.dart' as html;

/// The password form of the SolarEdge login page.
final class LoginForm {
  const LoginForm._({required this.action, required this.fields});

  final Uri action;
  final Map<String, String> fields;

  /// Returns null when the page has no form that takes a password. The page also has a
  /// corporate sign-in form, which must not receive the credentials.
  static LoginForm? parse(String page, {required Uri pageUrl}) {
    final form = html
        .parse(page)
        .querySelectorAll('form')
        .where((f) => f.querySelector('input[type="password"]') != null)
        .firstOrNull;
    if (form == null) return null;

    final action = Uri.tryParse(form.attributes['action'] ?? '');
    if (action == null) return null;

    return LoginForm._(
      action: pageUrl.resolveUri(action),
      fields: Map.unmodifiable({
        for (final input in form.querySelectorAll('input')) ?input.attributes['name']: input.attributes['value'] ?? '',
      }),
    );
  }

  Map<String, String> fill({required String username, required String password}) => {
    ...fields,
    'username': username,
    'password': password,
  };
}
