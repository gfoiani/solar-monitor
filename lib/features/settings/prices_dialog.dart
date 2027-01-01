import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/savings.dart';
import '../../providers.dart';
import '../../shared/format.dart';
import '../../shared/storage_guard.dart';

// Far above any real price: catches cents typed as euros.
const _maxPrice = 2;

Future<void> showPricesDialog(BuildContext context, WidgetRef ref) async {
  final prices = await showDialog<EnergyPrices>(
    context: context,
    builder: (_) => _PricesDialog(initial: ref.read(settingsProvider).value?.prices),
  );
  if (prices == null || !context.mounted) return;
  await reportStorageFailure(context, () => ref.read(settingsProvider.notifier).savePrices(prices));
}

class _PricesDialog extends StatefulWidget {
  const _PricesDialog({required this.initial});

  final EnergyPrices? initial;

  @override
  State<_PricesDialog> createState() => _PricesDialogState();
}

class _PricesDialogState extends State<_PricesDialog> {
  final _form = GlobalKey<FormState>();
  late final _buy = TextEditingController(text: _initialText(widget.initial?.buy));
  late final _sell = TextEditingController(text: _initialText(widget.initial?.sell));

  static String _initialText(double? price) => price == null ? '' : formatNumber(price, 3);

  @override
  void dispose() {
    _buy.dispose();
    _sell.dispose();
    super.dispose();
  }

  static String? _validate(String? text) {
    final price = parseDecimal(text ?? '');
    return price != null && price >= 0 && price <= _maxPrice
        ? null
        : 'Scrivi un prezzo in euro tra 0 e $_maxPrice, per esempio 0,25';
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final buy = parseDecimal(_buy.text);
    final sell = parseDecimal(_sell.text);
    if (buy != null && sell != null) Navigator.of(context).pop(EnergyPrices(buy: buy, sell: sell));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Prezzi dell\'energia'),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              _PriceField(
                controller: _buy,
                label: 'Quanto paghi',
                help: 'Totale della bolletta diviso per i kWh. Se hai le fasce, usa la media.',
                validator: _validate,
              ),
              _PriceField(
                controller: _sell,
                label: 'Quanto ti pagano',
                help: 'Per l\'energia che mandi alla rete. Scrivi 0 se non ti pagano nulla.',
                validator: _validate,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annulla')),
          FilledButton(onPressed: _save, child: const Text('Salva')),
        ],
      );
}

class _PriceField extends StatelessWidget {
  const _PriceField({required this.controller, required this.label, required this.help, required this.validator});

  final TextEditingController controller;
  final String label;
  final String help;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, helperText: help, suffixText: '€/kWh'),
        validator: validator,
      );
}
