import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/data/app_settings.dart';
import 'core/data/rejected_login_store.dart';
import 'providers.dart';

/// Changes that touch the settings, the open sessions and the saved readings together.
final accountActionsProvider = Provider<AccountActions>(AccountActions.new);

final class AccountActions {
  const AccountActions(this._ref);

  final Ref _ref;

  /// Readings of a plant that is no longer connected are forgotten, and so is an earlier
  /// refusal: accounts are saved only after the services accepted them.
  Future<void> save(AppSettings settings) async {
    final before = _ref.read(settingsProvider).value;
    await RejectedLoginStore.forget(_ref.read(secureStoreProvider));
    await _ref.read(settingsProvider.notifier).save(settings);
    final isSamePlant = before?.solarEdge?.siteId == settings.solarEdge?.siteId &&
        before?.foxEss?.serial == settings.foxEss?.serial;
    if (!isSamePlant) await _clearReadings();
  }

  /// Forgets credentials, prices and readings. Tries all of it even if one part fails.
  Future<void> deleteEverything() async {
    try {
      await _ref.read(settingsProvider.notifier).clear();
    } finally {
      await _clearReadings();
    }
  }

  /// Closes the repository first, or a late answer would be saved after the clearing.
  Future<void> _clearReadings() async {
    _ref.invalidate(repositoryProvider);
    await _ref.read(cacheStoreProvider).clear();
  }
}
