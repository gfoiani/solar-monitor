import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/energy/period.dart';
import '../providers.dart';
import 'format.dart';

// Before this FoxESS has no reports.
final _firstDate = DateTime(2020);

/// Chooses day, month or year, and moves between them.
class PeriodPicker extends ConsumerWidget {
  const PeriodPicker({super.key, required this.period, required this.kinds, required this.onChanged});

  final Period period;
  final List<PeriodKind> kinds;
  final ValueChanged<Period> onChanged;

  static String _name(PeriodKind kind) => switch (kind) {
        PeriodKind.day => 'Giorno',
        PeriodKind.month => 'Mese',
        PeriodKind.year => 'Anno',
      };

  Future<void> _pickDay(BuildContext context, DateTime now) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: period.start,
      firstDate: _firstDate,
      lastDate: now,
    );
    if (picked != null) onChanged(Period.day(picked));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final label = Text(
      formatPeriod(period),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium,
    );
    return Column(
      spacing: 8,
      children: [
        SegmentedButton<PeriodKind>(
          showSelectedIcon: false,
          segments: [
            for (final kind in kinds)
              ButtonSegment(value: kind, label: FittedBox(fit: BoxFit.scaleDown, child: Text(_name(kind)))),
          ],
          selected: {period.kind},
          // The start of a past year or month is a past day: the choice is never in the future.
          onSelectionChanged: (kinds) => onChanged(Period.of(kinds.single, period.start)),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Precedente',
              icon: const Icon(Icons.chevron_left, size: 32),
              onPressed: period.start.isAfter(_firstDate) ? () => onChanged(period.previous) : null,
            ),
            Expanded(
              child: period.kind == PeriodKind.day
                  ? TextButton(onPressed: () => _pickDay(context, now), child: label)
                  : label,
            ),
            IconButton(
              tooltip: 'Successivo',
              icon: const Icon(Icons.chevron_right, size: 32),
              onPressed: period.next.isFuture(now) ? null : () => onChanged(period.next),
            ),
          ],
        ),
      ],
    );
  }
}
