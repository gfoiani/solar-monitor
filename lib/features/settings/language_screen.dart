import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/app_language.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/choice_list.dart';
import '../../shared/storage_guard.dart';

/// Follows the phone, or keeps one language. Each has the name its speakers give it, so that
/// they find it whatever language is on.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return ChoiceScreen<AppLanguage?>(
      title: texts.language,
      options: {null: texts.phoneLanguage, for (final language in AppLanguage.values) language: language.nativeName},
      selected: ref.watch(languageProvider).value,
      onSelected: (language) =>
          reportStorageFailure(context, () => ref.read(languageProvider.notifier).choose(language)),
    );
  }
}
