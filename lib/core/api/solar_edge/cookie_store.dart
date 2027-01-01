import 'dart:io';

/// An immutable set of cookies, enough for the SolarEdge login.
///
/// Parsing is lenient on purpose: `dart:io` rejects values that browsers accept, and a
/// dropped cookie would break the login without saying why.
final class CookieStore {
  const CookieStore([this._cookies = const []]);

  final List<_Cookie> _cookies;

  CookieStore withResponse(Uri url, List<String> setCookieHeaders) {
    final received = setCookieHeaders.map((h) => _Cookie.parse(h, url)).nonNulls;
    return CookieStore(List.unmodifiable(
      received.fold<List<_Cookie>>(
        _cookies,
        (kept, cookie) => [
          ...kept.where((c) => !c.isSameAs(cookie)),
          if (!cookie.isExpired) cookie,
        ],
      ),
    ));
  }

  String? headerFor(Uri url) {
    final matching = _cookies.where((c) => c.appliesTo(url));
    return matching.isEmpty ? null : matching.map((c) => '${c.name}=${c.value}').join('; ');
  }

  String? valueFor(Uri url, String name) =>
      _cookies.where((c) => c.name == name && c.appliesTo(url)).firstOrNull?.value;
}

final class _Cookie {
  const _Cookie({
    required this.name,
    required this.value,
    required this.domain,
    required this.isHostOnly,
    required this.path,
    required this.isExpired,
  });

  final String name;
  final String value;
  final String domain;
  final bool isHostOnly;
  final String path;
  final bool isExpired;

  static _Cookie? parse(String header, Uri url) {
    final parts = header.split(';').map((p) => p.trim()).toList();
    final (name, value) = _split(parts.first);
    if (name.isEmpty || value == null) return null;

    final attributes = {
      for (final (key, attribute) in parts.skip(1).map(_split)) key.toLowerCase(): attribute ?? '',
    };
    final declared = (attributes['domain'] ?? '').toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    if (declared.isNotEmpty && !_isWithin(url.host, declared)) return null;

    final path = attributes['path'] ?? '';
    return _Cookie(
      name: name,
      value: value,
      domain: declared.isEmpty ? url.host : declared,
      isHostOnly: declared.isEmpty,
      path: path.startsWith('/') ? path : '/',
      isExpired: _isExpired(attributes),
    );
  }

  bool isSameAs(_Cookie other) => name == other.name && domain == other.domain && path == other.path;

  bool appliesTo(Uri url) {
    final isDomainMatch = isHostOnly ? url.host == domain : _isWithin(url.host, domain);
    final prefix = path.endsWith('/') ? path : '$path/';
    return isDomainMatch && (url.path == path || '${url.path}/'.startsWith(prefix));
  }

  static bool _isWithin(String host, String domain) => host == domain || host.endsWith('.$domain');

  static (String, String?) _split(String part) {
    final index = part.indexOf('=');
    return index < 0
        ? (part, null)
        : (part.substring(0, index).trim(), part.substring(index + 1).trim());
  }

  static bool _isExpired(Map<String, String> attributes) {
    final maxAge = int.tryParse(attributes['max-age'] ?? '');
    if (maxAge != null) return maxAge <= 0;
    final expires = attributes['expires'];
    if (expires == null) return false;
    try {
      return HttpDate.parse(expires).isBefore(DateTime.now());
    } on HttpException {
      return false; // Unreadable date: keep it for the session, as browsers do.
    }
  }
}
