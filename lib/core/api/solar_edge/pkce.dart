import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// A PKCE pair: the login sends [challenge] first and proves it later with [verifier].
final class Pkce {
  Pkce._(this.verifier) : challenge = _encode(sha256.convert(ascii.encode(verifier)).bytes);

  factory Pkce.generate() {
    final random = Random.secure();
    return Pkce._(_encode(List.generate(_verifierBytes, (_) => random.nextInt(256))));
  }

  static const _verifierBytes = 32;

  final String verifier;
  final String challenge;

  static String _encode(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
}
