import 'package:material_ui/material_ui.dart';

import '../../core/energy/currency.dart';
import '../../core/energy/period.dart';
import '../../core/energy/prices.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/format.dart';
import '../../shared/where_to_find.dart';

// A new contract is often known before it starts.
const _monthsAhead = 12;

/// Asks for a price and the month it starts. [initial] is the one to correct, if any;
/// [others] are those it stands next to. The first of all has no month: it covers
/// everything before the second.
Future<PriceEntry?> showPriceDialog(
  BuildContext context, {
  required DateTime now,
  required Currency currency,
  PriceEntry? initial,
  List<PriceEntry> others = const [],
}) => showDialog<PriceEntry>(
  context: context,
  builder: (_) => _PriceDialog(now: now, currency: currency, initial: initial, others: others),
);

class _PriceDialog extends StatefulWidget {
  const _PriceDialog({required this.now, required this.currency, required this.initial, required this.others});

  final DateTime now;
  final Currency currency;
  final PriceEntry? initial;
  final List<PriceEntry> others;

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final _form = GlobalKey<FormState>();
  final _buy = TextEditingController();
  final _sell = TextEditingController();
  bool _isFilled = false;
  late Period _month = Period.month(widget.initial?.from ?? (widget.others.isEmpty ? firstDataDate : widget.now));

  bool get _isFirst =>
      widget.others.isEmpty || widget.others.every((e) => widget.initial?.from.isBefore(e.from) ?? false);
  bool get _isReplacing => widget.others.any((e) => e.from == _month.start);

  /// Correcting a price rewrites the past; someone whose price went up wants a new one.
  bool get _changesThePast => widget.initial?.from.isBefore(Period.month(widget.now).start) ?? false;

  String _monthNote(AppLocalizations texts) {
    final isMovedLater = widget.initial?.from.isBefore(_month.start) ?? false;
    return [
      if (_isReplacing) texts.priceReplaces,
      if (isMovedLater) texts.priceUncovers,
      if (!_isReplacing && !isMovedLater) texts.priceKeepsPast,
    ].join(' ');
  }

  String _title(AppLocalizations texts) {
    if (widget.initial != null) return texts.priceTitleEdit;
    return _isFirst ? texts.energyPrices : texts.priceTitleNew;
  }

  /// Only once: after that the text belongs to the user.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prices = widget.initial?.prices;
    if (_isFilled || prices == null) return;
    _isFilled = true;
    final formats = Formats.of(context);
    _buy.text = formats.price(prices.buy);
    _sell.text = formats.price(prices.sell);
  }

  @override
  void dispose() {
    _buy.dispose();
    _sell.dispose();
    super.dispose();
  }

  String? _validate(String? text) {
    final Currency(:maxPrice, :exampleBuy) = widget.currency;
    final price = parseDecimal(text ?? '');
    if (price != null && price >= 0 && price <= maxPrice) return null;
    final formats = Formats.of(context);
    return formats.texts.priceInvalid(formats.wholeMoney(maxPrice, widget.currency), formats.price(exampleBuy));
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final buy = parseDecimal(_buy.text);
    final sell = parseDecimal(_sell.text);
    if (buy == null || sell == null) return;
    Navigator.of(context).pop(
      PriceEntry(
        from: _month.start,
        prices: EnergyPrices(buy: buy, sell: sell),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final currency = widget.currency;
    return AlertDialog(
      title: Text(_title(texts)),
      scrollable: true,
      content: Form(
        key: _form,
        child: SizedBox(
          // Or opening the steps would change the width of the dialog.
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (_changesThePast) Text(texts.priceChangesPast),
              if (!_isFirst)
                _MonthField(
                  month: _month,
                  last: Period.month(DateTime(widget.now.year, widget.now.month + _monthsAhead)),
                  note: _monthNote(texts),
                  onChanged: (month) => setState(() => _month = month),
                ),
              _PriceField(
                controller: _buy,
                label: texts.buyLabel,
                example: texts.forExample(formats.price(currency.exampleBuy)),
                help: texts.buyHelp(currency.code),
                unit: '${currency.symbol}/kWh',
                validator: _validate,
              ),
              WhereToFind(question: texts.buyQuestion, steps: texts.buySteps(currency.code)),
              _PriceField(
                controller: _sell,
                label: texts.sellLabel,
                example: texts.forExample(formats.price(currency.exampleSell)),
                help: texts.sellHelp,
                unit: '${currency.symbol}/kWh',
                validator: _validate,
              ),
              WhereToFind(question: texts.sellQuestion, steps: texts.sellSteps(currency.code)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(texts.cancel)),
        FilledButton(onPressed: _save, child: Text(texts.save)),
      ],
    );
  }
}

class _MonthField extends StatelessWidget {
  const _MonthField({required this.month, required this.last, required this.note, required this.onChanged});

  final Period month;
  final Period last;
  final String note;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final text = Theme.of(context).textTheme;
    // The very first month belongs to the price that covers everything before the others.
    final earlier = month.previous.start.isAfter(firstDataDate) ? month.previous : null;
    final later = month.start.isBefore(last.start) ? month.next : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(texts.validFrom, style: text.bodyMedium),
        Row(
          children: [
            IconButton(
              tooltip: texts.previousMonth,
              icon: const Icon(Icons.chevron_left, size: 32),
              onPressed: earlier == null ? null : () => onChanged(earlier),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(formats.period(month), textAlign: TextAlign.center, style: text.titleMedium),
              ),
            ),
            IconButton(
              tooltip: texts.nextMonth,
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
  const _PriceField({
    required this.controller,
    required this.label,
    required this.example,
    required this.help,
    required this.unit,
    required this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String example;
  final String help;
  final String unit;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label, hintText: example, helperText: help, suffixText: unit),
    validator: validator,
  );
}
