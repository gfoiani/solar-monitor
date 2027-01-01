import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/home/home_screen.dart';
import 'features/settings/delete_dialog.dart';
import 'features/setup/setup_screen.dart';
import 'l10n/app_localizations.dart';
import 'providers.dart';
import 'shared/energy_colors.dart';
import 'shared/message_view.dart';
import 'shared/resolve_locale.dart';

class SolarMonitorApp extends ConsumerWidget {
  const SolarMonitorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    final chosen = language.value;
    final phone = View.of(context).platformDispatcher.locales;
    return MaterialApp(
      title: 'Solar Monitor',
      debugShowCheckedModeBanner: false,
      // Null follows the phone, also when its language changes while the app is open.
      locale: chosen == null ? null : resolveLocale(phone, chosen: chosen),
      localeListResolutionCallback: (locales, _) => resolveLocale(locales ?? const []),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      // Until the choice is known, no text in what may be the wrong language.
      home: language.isLoading && !language.hasValue ? const _Waiting() : const _Root(),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return switch (ref.watch(settingsProvider)) {
      AsyncData(value: null) => const SetupScreen(),
      AsyncData() => const HomeScreen(),
      AsyncError() => Scaffold(
        body: MessageView(
          icon: Icons.lock_outline,
          message: texts.settingsUnreadable,
          actionLabel: texts.retry,
          onAction: () => ref.invalidate(settingsProvider),
          otherLabel: texts.startOver,
          onOther: () => confirmAndDeleteEverything(context, ref),
        ),
      ),
      _ => const _Waiting(),
    };
  }
}
