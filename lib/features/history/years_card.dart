import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/energy/period.dart';
import '../../core/energy/production_history.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/bar_row.dart';
import '../../shared/energy_colors.dart';
import '../../shared/format.dart';
import '../../shared/section_card.dart';

/// Production of a month or a year next to the same one of the other years.
class YearsCard extends ConsumerWidget {
  const YearsCard({super.key, required this.period});

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final history = ref.watch(productionHistoryProvider);
    // While the plant changes the old values belong to another one.
    final reading = history.isReloading ? null : history.value;
    if (reading == null) return const SizedBox.shrink();

    final style = Theme.of(context).textTheme.bodySmall;
    final savedAt = reading.savedAt;
    final years = savedAt == null ? null : reading.value?.compare(period, savedAt);
    if (reading.value == null && reading.error != null) {
      return SectionCard(
        title: texts.productionByYear,
        child: Text(texts.yearsUnavailable, style: style),
      );
    }
    if (years == null || years.length < 2) return const SizedBox.shrink();

    final change = changeFromYearBefore(years, period.start.year);
    final highest = years.map((y) => y.kwh).reduce(max);
    return SectionCard(
      title: texts.productionByYear,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (change != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_sentence(change, formats), style: Theme.of(context).textTheme.titleMedium),
            ),
          for (final year in years)
            BarRow(
              label: formats.period(year.period),
              note: switch (year.coverage) {
                Coverage.whole => null,
                Coverage.ongoing => texts.yearOngoing,
                Coverage.partial => texts.yearPartial,
              },
              value: formats.kwh(year.kwh),
              part: highest == 0 ? 0 : year.kwh / highest,
              color: EnergyColors.of(context).sun,
              isFaded: year.period != period,
            ),
          if (reading.error != null && savedAt != null) Text(texts.savedData(formats.dayTime(savedAt)), style: style),
        ],
      ),
    );
  }

  String _sentence(double change, Formats formats) {
    final AppLocalizations texts = formats.texts;
    final before = '${period.start.year - 1}';
    final percent = (change * 100).round();
    final amount = formats.wholePercent(percent.abs());
    return switch (percent) {
      0 => texts.yearsSame(before),
      > 0 => texts.yearsMore(amount, before),
      _ => texts.yearsLess(amount, before),
    };
  }
}
