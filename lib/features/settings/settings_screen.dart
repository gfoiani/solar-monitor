import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../setup/setup_screen.dart';
import 'currency_screen.dart';
import 'delete_dialog.dart';
import 'language_screen.dart';
import 'prices_screen.dart';
import 'theme_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final currency = ref.watch(currencyProvider);
    final settings = ref.watch(settingsProvider).value;
    final prices = settings?.prices?.at(ref.watch(clockProvider)());
    String status(Object? account) => account == null ? texts.notConnected : texts.connected;
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(title: Text(texts.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.link),
            title: Text(texts.connections),
            subtitle: Text(
              [
                texts.serviceSays(ApiService.solarEdge.label, status(settings?.solarEdge)),
                texts.serviceSays(ApiService.foxEss.label, status(settings?.foxEss)),
              ].join('\n'),
            ),
            onTap: () => open(const SetupScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: Text(texts.energyPrices),
            subtitle: Text(
              prices == null
                  ? texts.pricesToSet
                  : texts.pricesNow(formats.priceIn(currency, prices.buy), formats.priceIn(currency, prices.sell)),
            ),
            onTap: () => open(const PricesScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.currency_exchange),
            title: Text(texts.currency),
            subtitle: Text(currencyTitle(currency, texts)),
            onTap: () => open(const CurrencyScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(texts.language),
            subtitle: Text(ref.watch(languageProvider).value?.nativeName ?? texts.phoneLanguage),
            onTap: () => open(const LanguageScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(texts.theme),
            subtitle: Text(themeName(ref.watch(themeProvider).value, texts)),
            onTap: () => open(const ThemeScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(texts.deleteAll),
            onTap: () => confirmAndDeleteEverything(context, ref),
          ),
          // Left out when it cannot be read: nothing depends on it.
          if (ref.watch(appVersionProvider).value case final version?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Text(
                texts.appVersion(version),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
