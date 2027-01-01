import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../shared/format.dart';
import '../setup/setup_screen.dart';
import 'delete_dialog.dart';
import 'prices_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final prices = settings?.prices;
    String status(Object? account) => account == null ? 'Non collegato' : 'Collegato';
    return Scaffold(
      appBar: AppBar(title: const Text('Impostazioni')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.link),
            title: const Text('Collegamenti'),
            subtitle: Text('SolarEdge: ${status(settings?.solarEdge)}\nFoxESS: ${status(settings?.foxEss)}'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SetupScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.euro),
            title: const Text('Prezzi dell\'energia'),
            subtitle: Text(
              prices == null
                  ? 'Da impostare'
                  : 'Paghi ${formatNumber(prices.buy, 3)} €, ti pagano ${formatNumber(prices.sell, 3)} € al kWh',
            ),
            onTap: () => showPricesDialog(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Cancella tutti i dati'),
            onTap: () => confirmAndDeleteEverything(context, ref),
          ),
        ],
      ),
    );
  }
}
