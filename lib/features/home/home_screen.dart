import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../history/history_tab.dart';
import '../plant/plant_tab.dart';
import '../savings/savings_tab.dart';
import '../settings/settings_screen.dart';
import '../setup/setup_screen.dart';
import '../today/today_tab.dart';

enum _Tab {
  today(Icons.wb_sunny_outlined),
  history(Icons.bar_chart),
  savings(Icons.savings_outlined),
  plant(Icons.solar_power_outlined);

  const _Tab(this.icon);

  final IconData icon;

  String label(AppLocalizations texts) => switch (this) {
    today => texts.tabToday,
    history => texts.tabHistory,
    savings => texts.tabSavings,
    plant => texts.tabPlant,
  };
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _Tab _tab = _Tab.today;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // What was "now" when the phone went in the pocket is not any more.
    _lifecycle = AppLifecycleListener(
      onShow: () {
        ref.invalidate(liveProvider);
        ref.invalidate(batteryCapacityProvider);
        // Every period: the saved copies spare the calls for those that cannot have changed.
        ref.invalidate(periodProvider);
        ref.invalidate(plantDetailsProvider);
        ref.invalidate(panelsProvider);
        ref.invalidate(productionHistoryProvider);
        ref.read(historyPeriodProvider.notifier).catchUp();
        ref.read(savingsPeriodProvider.notifier).catchUp();
        ref.read(panelsPeriodProvider.notifier).catchUp();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isDemo = ref.watch(settingsProvider.select((s) => s.value?.isDemo ?? false));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solar Monitor'),
        actions: [
          IconButton(
            tooltip: texts.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(const SettingsScreen()),
          ),
        ],
      ),
      body: Column(
        children: [
          if (isDemo) _DemoBanner(onConnect: () => _open(const SetupScreen())),
          Expanded(
            child: switch (_tab) {
              _Tab.today => const TodayTab(),
              _Tab.history => const HistoryTab(),
              _Tab.savings => const SavingsTab(),
              _Tab.plant => const PlantTab(),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (index) => setState(() => _tab = _Tab.values[index]),
        destinations: [
          for (final tab in _Tab.values) NavigationDestination(icon: Icon(tab.icon), label: tab.label(texts)),
        ],
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                texts.sampleDataBanner,
                style: TextStyle(color: scheme.onTertiaryContainer, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: onConnect, child: Text(texts.connect)),
          ],
        ),
      ),
    );
  }
}
