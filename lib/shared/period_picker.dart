import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/energy/period.dart';
import '../l10n/app_localizations.dart';
import '../providers.dart';
import 'format.dart';

/// Chooses day, week, month or year, and moves between them.
class PeriodPicker extends ConsumerWidget {
  const PeriodPicker({super.key, required this.period, required this.kinds, required this.notifier});

  final Period period;
  final List<PeriodKind> kinds;
  final PeriodNotifier notifier;

  static String _name(PeriodKind kind, AppLocalizations texts) => switch (kind) {
    PeriodKind.day => texts.day,
    PeriodKind.week => texts.week,
    PeriodKind.month => texts.month,
    PeriodKind.year => texts.year,
  };

  /// Any day will do: it opens the period that holds it.
  Future<void> _pickDate(BuildContext context, DateTime now) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: notifier.date,
      firstDate: firstDataDate,
      lastDate: now,
      initialDatePickerMode: period.kind == PeriodKind.year ? DatePickerMode.year : DatePickerMode.day,
    );
    if (picked != null) notifier.goTo(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final now = ref.watch(clockProvider)();
    final earlier = earlierThan(period);
    final later = laterThan(period, now);
    return Column(
      spacing: 8,
      children: [
        SegmentedButton<PeriodKind>(
          showSelectedIcon: false,
          style: const ButtonStyle(padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6))),
          segments: [
            for (final kind in kinds)
              ButtonSegment(
                value: kind,
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(_name(kind, texts))),
              ),
          ],
          selected: {period.kind},
          onSelectionChanged: (kinds) => notifier.changeKind(kinds.single),
        ),
        Row(
          children: [
            IconButton(
              tooltip: texts.previous,
              icon: const Icon(Icons.chevron_left, size: 32),
              onPressed: earlier == null ? null : () => notifier.select(earlier),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: () => _pickDate(context, now),
                icon: Icon(Icons.calendar_month_outlined, semanticLabel: texts.pickDate),
                label: Text(
                  formats.period(period),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: texts.next,
              icon: const Icon(Icons.chevron_right, size: 32),
              onPressed: later == null ? null : () => notifier.select(later),
            ),
          ],
        ),
      ],
    );
  }
}
