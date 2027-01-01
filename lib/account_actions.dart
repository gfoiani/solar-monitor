import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/api/api_exception.dart';
import 'core/data/app_settings.dart';
import 'core/data/cloud_plant_repository.dart';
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
    await _forgetReadings({
      if (before?.solarEdge?.siteId != settings.solarEdge?.siteId) ApiService.solarEdge,
      if (before?.foxEss?.serial != settings.foxEss?.serial) ApiService.foxEss,
    });
  }

  /// Forgets the credentials and the readings of one service. The refusal of a password goes
  /// last: as long as the account is saved, it stops the app from sending it again.
  Future<void> disconnect(ApiService service) async {
    final settings = _ref.read(settingsProvider).value;
    if (settings == null) return;
    await _ref.read(settingsProvider.notifier).save(settings.without(service));
    try {
      await _forgetReadings({service});
    } finally {
      if (service == ApiService.solarEdge) await RejectedLoginStore.forget(_ref.read(secureStoreProvider));
    }
  }

  /// Forgets credentials, prices and readings. Tries all of it even if one part fails.
  Future<void> deleteEverything() async {
    try {
      await _ref.read(settingsProvider.notifier).clear();
    } finally {
      _closeRepository();
      await _ref.read(cacheStoreProvider).clear();
    }
  }

  Future<void> _forgetReadings(Set<ApiService> services) async {
    if (services.isEmpty) return;
    _closeRepository();
    for (final service in services) {
      await _ref.read(cacheStoreProvider).removeAll(prefix: CloudPlantRepository.keyPrefixOf(service));
    }
  }

  /// Or a late answer would be saved after the readings were forgotten.
  void _closeRepository() => _ref.invalidate(repositoryProvider);
}
