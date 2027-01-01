import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../core/energy/prices.dart';
import '../../shared/format.dart';

// Far above any real price: catches cents typed as euros.
const _maxPrice = 2;

// A new contract is often known before it starts.
const _monthsAhead = 12;

/// Asks for a price and the month it starts. [initial] is the one to correct, if any;
/// [others] are those it stands next to. The first of all has no month: it covers
/// everything before the second.
Future<PriceEntry?> showPriceDialog(
  BuildContext context, {
  required DateTime now,
  PriceEntry? initial,
  List<PriceEntry> others = const [],
}) =>
    showDialog<PriceEntry>(
      context: context,
      builder: (_) => _PriceDialog(now: now, initial: initial, others: others),
    );

class _PriceDialog extends StatefulWidget {
  const _PriceDialog({required this.now, required this.initial, required this.others});

  final DateTime now;
  final PriceEntry? initial;
  final List<PriceEntry> others;

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final _form = GlobalKey<FormState>();
  late final _buy = TextEditingController(text: _initialText(widget.initial?.prices.buy));
  late final _sell = TextEditingController(text: _initialText(widget.initial?.prices.sell));
  late Period _month = Period.month(
    widget.initial?.from ?? (widget.others.isEmpty ? firstDataDate : widget.now),
  );

  bool get _isFirst =>
      widget.others.isEmpty || widget.others.every((e) => widget.initial?.from.isBefore(e.from) ?? false);
  bool get _isReplacing => widget.others.any((e) => e.from == _month.start);

  /// Correcting a price rewrites the past; someone whose price went up wants a new one.
  bool get _changesThePast => widget.initial?.from.isBefore(Period.month(widget.now).start) ?? false;

  String get _monthNote {
    final isMovedLater = widget.initial?.from.isBefore(_month.start) ?? false;
    return [
      if (_isReplacing) 'Sostituisce il prezzo già impostato da questo mese.',
      if (isMovedLater) 'I mesi che restano scoperti tornano al prezzo precedente.',
      if (!_isReplacing && !isMovedLater) 'I mesi prima restano calcolati con il loro prezzo.',
    ].join(' ');
  }

  String get _title {
    if (widget.initial != null) return 'Correggi il prezzo';
    return _isFirst ? 'Prezzi dell\'energia' : 'Nuovo prezzo';
  }

  static String _initialText(double? price) => price == null ? '' : formatPrice(price);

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
    if (buy == null || sell == null) return;
    Navigator.of(context).pop(PriceEntry(from: _month.start, prices: EnergyPrices(buy: buy, sell: sell)));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_title),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (_changesThePast)
                const Text(
                  'Cambia anche il calcolo dei mesi passati che usano questo prezzo. Se invece il '
                  'prezzo è cambiato da poco, annulla e aggiungine uno nuovo.',
                ),
              if (!_isFirst)
                _MonthField(
                  month: _month,
                  last: Period.month(DateTime(widget.now.year, widget.now.month + _monthsAhead)),
                  note: _monthNote,
                  onChanged: (month) => setState(() => _month = month),
                ),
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

class _MonthField extends StatelessWidget {
  const _MonthField({required this.month, required this.last, required this.note, required this.onChanged});

  final Period month;
  final Period last;
  final String note;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // The very first month belongs to the price that covers everything before the others.
    final earlier = month.previous.start.isAfter(firstDataDate) ? month.previous : null;
    final later = month.start.isBefore(last.start) ? month.next : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Vale dall\'inizio di', style: text.bodyMedium),
        Row(
          children: [
            IconButton(
              tooltip: 'Mese precedente',
              icon: const Icon(Icons.chevron_left, size: 32),
              onPressed: earlier == null ? null : () => onChanged(earlier),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(formatPeriod(month), textAlign: TextAlign.center, style: text.titleMedium),
              ),
            ),
            IconButton(
              tooltip: 'Mese successivo',
              icon: const Icon(Icons.chevron_right, size: 32),
              onPressed: later == null ? null : () => onChanged(later),
            ),
          ],
        ),
        Text(note, style: text.bodySmall),
      ],
    );
  }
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
