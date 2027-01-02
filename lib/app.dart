import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/data/theme_choice.dart';
import 'features/home/home_screen.dart';
import 'features/settings/delete_dialog.dart';
import 'features/setup/setup_screen.dart';
import 'l10n/app_localizations.dart';
import 'providers.dart';
import 'shared/energy_colors.dart';
import 'shared/message_view.dart';
import 'shared/resolve_locale.dart';

class SolarMonitorApp extends ConsumerStatefulWidget {
  const SolarMonitorApp({super.key});

  @override
  ConsumerState<SolarMonitorApp> createState() => _SolarMonitorAppState();
}

class _SolarMonitorAppState extends ConsumerState<SolarMonitorApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone also says how to write dates and numbers in a chosen language.
  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(languageProvider);
    final theme = ref.watch(themeProvider);
    final phone = View.of(context).platformDispatcher.locales;
    return MaterialApp(
      title: 'Solar Monitor',
      debugShowCheckedModeBanner: false,
      locale: resolveLocale(phone, chosen: language.value),
      // Already resolved: Flutter alone would drop the country.
      localeListResolutionCallback: (locales, _) => locales?.firstOrNull,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: switch (theme.value) {
        null => ThemeMode.system,
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark => ThemeMode.dark,
      },
      builder: (_, child) => _SystemBar(child: child!),
      // Until the choices are known, no text in what may be the wrong language or colors.
      home: _isUnknown(language) || _isUnknown(theme) ? const _Waiting() : const _Root(),
    );
  }
}

bool _isUnknown(AsyncValue<Object?> choice) => choice.isLoading && !choice.hasValue;

/// Colors the navigation bar of Android like the app: on its own it follows the phone. Color and
/// buttons go together, or on some versions the buttons would not be seen.
class _SystemBar extends StatelessWidget {
  const _SystemBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: theme.scaffoldBackgroundColor,
        // Android 15 draws the app behind the bar, and its own veil would be light on a dark app.
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: switch (theme.brightness) {
          Brightness.light => Brightness.dark,
          Brightness.dark => Brightness.light,
        },
      ),
      child: child,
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
