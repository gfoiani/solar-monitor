import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../api/solar_edge/rejection_memory.dart';
import 'app_settings.dart';
import 'key_value_store.dart';

const _key = 'solarEdge.rejected.v1';

/// Keeps a fingerprint of the refused credentials, so that it says nothing about new ones.
/// The store behind it must be the encrypted one.
final class RejectedLoginStore implements RejectionMemory {
  const RejectedLoginStore(this._store, this._account);

  final KeyValueStore _store;
  final SolarEdgeAccount _account;

  /// For when the user confirms the credentials: the service has just accepted them.
  static Future<void> forget(KeyValueStore store) => store.write(_key, '');

  String get _fingerprint =>
      sha256.convert(utf8.encode(jsonEncode([_account.email, _account.password]))).toString();

  @override
  Future<bool> isRejected() async {
    try {
      return await _store.read(_key) == _fingerprint;
    } on StorageException {
      return false; // Nothing is known: the client still stops after one refusal.
    }
  }

  @override
  Future<void> remember() async {
    try {
      await _store.write(_key, _fingerprint);
    } on StorageException {
      // The client remembers it for as long as the app is open.
    }
  }
}
