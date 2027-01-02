import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/plant_repository.dart';
import '../../core/energy/panel_comparison.dart';
import '../../core/energy/period.dart';
import '../../providers.dart';
import '../../shared/bar_row.dart';
import '../../shared/energy_colors.dart';
import '../../shared/format.dart';
import '../../shared/period_picker.dart';
import '../../shared/section_card.dart';

/// The panels next to each other, to find one that is dirty, shaded or broken.
class PanelsCard extends ConsumerWidget {
  const PanelsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Formats.of(context).texts;
    final period = ref.watch(panelsPeriodProvider);
    final panels = ref.watch(panelsProvider(period));
    final reading = panels.isReloading ? null : panels.value;
    final hasNothingToCompare = reading != null && reading.error == null && (reading.value?.isEmpty ?? true);
    if (hasNothingToCompare) return const SizedBox.shrink();
    return SectionCard(
      title: texts.comparePanels,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          PeriodPicker(
            period: period,
            kinds: const [PeriodKind.month, PeriodKind.year],
            notifier: ref.read(panelsPeriodProvider.notifier),
          ),
          if (reading != null)
            _Comparison(reading: reading)
          else if (panels.hasError)
            Text(texts.panelsUnavailable)
          else
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({required this.reading});

  final SourceReading<List<PanelEnergy>> reading;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final panels = reading.value;
    if (panels == null) return Text(texts.panelsUnavailable);

    final style = Theme.of(context).textTheme.bodySmall;
    final savedAt = reading.savedAt;
    final comparison = PanelComparison.of(panels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (reading.error != null && savedAt != null) Text(texts.savedData(formats.dayTime(savedAt)), style: style),
        if (comparison == null)
          Text(texts.panelsTooLittle)
        else ...[
          _Verdict(comparison: comparison),
          _Bars(comparison: comparison),
          Text(texts.panelsNote, style: style),
        ],
      ],
    );
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.comparison});

  final PanelComparison comparison;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final PanelComparison(:weakCount, :unknownCount) = comparison;
    if (weakCount == 0 && unknownCount == 0) {
      return _VerdictLine(
        icon: Icon(Icons.check_circle_outline, color: EnergyColors.of(context).battery),
        text: texts.panelsAlike,
      );
    }
    return Column(
      spacing: 8,
      children: [
        if (weakCount > 0)
          _VerdictLine(icon: const _WarningIcon(), text: texts.panelsWeak(weakCount, formats.percent(weakPanelFrom))),
        if (unknownCount > 0) _VerdictLine(icon: const _WarningIcon(), text: texts.panelsUnknown(unknownCount)),
      ],
    );
  }
}

class _VerdictLine extends StatelessWidget {
  const _VerdictLine({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      icon,
      Expanded(child: Text(text)),
    ],
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.comparison});

  final PanelComparison comparison;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final highest = comparison.panels.first.kwh ?? 0;
    return Column(
      children: [
        for (final panel in comparison.panels)
          BarRow(
            label: panel.name,
            value: formats.kwh(panel.kwh),
            change: switch (panel.difference) {
              final difference? => formats.change(difference),
              null => '',
            },
            icon: panel.isWeak ? _WarningIcon(size: 18, label: formats.texts.panelIsWeak) : null,
            part: highest == 0 ? 0 : (panel.kwh ?? 0) / highest,
            color: EnergyColors.of(context).sun,
          ),
      ],
    );
  }
}

class _WarningIcon extends StatelessWidget {
  const _WarningIcon({this.size, this.label});

  final double? size;

  /// For screen readers, where no words say it already.
  final String? label;

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.warning_amber_rounded, size: size, color: Theme.of(context).colorScheme.error, semanticLabel: label);
}
