import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/currency.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/choice_list.dart';
import '../../shared/storage_guard.dart';

/// 'Euro (€)'
String currencyTitle(Currency currency, AppLocalizations texts) =>
    '${texts.currencyName(currency.code)} (${currency.symbol})';

/// Says what the prices are in. It converts none of them.
class CurrencyScreen extends ConsumerWidget {
  const CurrencyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return ChoiceScreen<Currency>(
      title: texts.currency,
      note: texts.currencyNote,
      options: {for (final currency in Currency.values) currency: currencyTitle(currency, texts)},
      selected: ref.watch(currencyProvider),
      onSelected: (currency) =>
          reportStorageFailure(context, () => ref.read(settingsProvider.notifier).saveCurrency(currency)),
    );
  }
}
