import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/home/home_screen.dart';
import 'features/settings/delete_dialog.dart';
import 'features/setup/setup_screen.dart';
import 'providers.dart';
import 'shared/energy_colors.dart';
import 'shared/message_view.dart';

class SolarMonitorApp extends StatelessWidget {
  const SolarMonitorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Solar Monitor',
        debugShowCheckedModeBanner: false,
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        home: const _Root(),
      );
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(settingsProvider)) {
        AsyncData(value: null) => const SetupScreen(),
        AsyncData() => const HomeScreen(),
        AsyncError() => Scaffold(
            body: MessageView(
              icon: Icons.lock_outline,
              message: 'Non riesco a leggere le impostazioni salvate su questo telefono.',
              actionLabel: 'Riprova',
              onAction: () => ref.invalidate(settingsProvider),
              otherLabel: 'Ricomincia da capo',
              onOther: () => confirmAndDeleteEverything(context, ref),
            ),
          ),
        _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
      };
}
