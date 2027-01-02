import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/theme_choice.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/choice_list.dart';
import '../../shared/storage_guard.dart';

String themeName(ThemeChoice? theme, AppLocalizations texts) => switch (theme) {
  null => texts.phoneTheme,
  ThemeChoice.light => texts.lightTheme,
  ThemeChoice.dark => texts.darkTheme,
};

/// Follows the phone, or stays light or dark.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return ChoiceScreen<ThemeChoice?>(
      title: texts.theme,
      options: {
        for (final theme in [null, ...ThemeChoice.values]) theme: themeName(theme, texts),
      },
      selected: ref.watch(themeProvider).value,
      onSelected: (theme) => reportStorageFailure(context, () => ref.read(themeProvider.notifier).choose(theme)),
    );
  }
}
