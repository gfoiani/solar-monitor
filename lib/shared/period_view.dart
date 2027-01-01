import 'package:material_ui/material_ui.dart';

import '../core/energy/energy_summary.dart';
import '../core/energy/period.dart';
import '../core/energy/period_energy.dart';
import 'energy_chart.dart';
import 'energy_colors.dart';
import 'format.dart';
import 'period_loader.dart';
import 'reading_notices.dart';
import 'section_card.dart';
import 'share_bar.dart';
import 'stat_tile.dart';

// In pixels a second: slower movements are not meant as a swipe.
const _swipeVelocity = 200.0;

/// The numbers of one period: totals, the chart, where energy came from and went.
class PeriodView extends StatelessWidget {
  const PeriodView({super.key, required this.period, this.title, this.onChanged});

  final Period period;
  final String? title;

  /// Lets the period be swiped to the one before or after.
  final ValueChanged<Period>? onChanged;

  /// The page follows the finger: towards the right comes the past.
  void _swipe(DragEndDetails details, DateTime now, ValueChanged<Period> onChanged) {
    final target = switch (details.primaryVelocity ?? 0) {
      > _swipeVelocity => earlierThan(period),
      < -_swipeVelocity => laterThan(period, now),
      _ => null,
    };
    if (target != null) onChanged(target);
  }

  @override
  Widget build(BuildContext context) => PeriodLoader(
        period: period,
        builder: (reading, energy, now) {
          final summary = energy.summary;
          final onChanged = this.onChanged;
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ...periodNotices(reading, energy, now),
              _Totals(title: title, energy: energy),
              if (energy.production != null) _ChartCard(energy: energy, canSwipe: onChanged != null),
              if (summary != null) ...[_UseCard(summary: summary), _ProductionCard(summary: summary)],
            ],
          );
          if (onChanged == null) return content;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The arrows do the same for screen readers.
            excludeFromSemantics: true,
            onHorizontalDragEnd: (details) => _swipe(details, now, onChanged),
            child: content,
          );
        },
      );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.energy, required this.canSwipe});

  final PeriodEnergy energy;
  final bool canSwipe;

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Andamento',
        child: Column(
          children: [
            EnergyChart(energy: energy),
            if (canSwipe) ...[
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  'Scorri di lato per cambiare periodo',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            _NumbersTable(energy: energy),
          ],
        ),
      );
}

class _Totals extends StatelessWidget {
  const _Totals({required this.title, required this.energy});

  final String? title;
  final PeriodEnergy energy;

  @override
  Widget build(BuildContext context) {
    final colors = EnergyColors.of(context);
    final summary = energy.summary;
    return SectionCard(
      title: title,
      child: TileGrid(
        tiles: [
          StatTile(
            label: 'Prodotta',
            // Every number on the screen must cover the same hours.
            value: formatKwh(summary?.production ?? energy.production),
            icon: Icons.wb_sunny_outlined,
            color: colors.sun,
          ),
          StatTile(
            label: 'Consumata',
            value: formatKwh(summary?.consumption),
            icon: Icons.home_outlined,
            color: colors.home,
          ),
        ],
      ),
    );
  }
}

class _UseCard extends StatelessWidget {
  const _UseCard({required this.summary});

  final EnergySummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = EnergyColors.of(context);
    return SectionCard(
      title: 'L\'energia usata in casa',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Headline(
            value: formatPercent(summary.selfSufficiencyRatio),
            text: 'non è stata comprata dalla rete (autosufficienza)',
          ),
          ShareBar(
            parts: [
              SharePart(label: 'Dal sole', kwh: summary.usedDirectly, color: colors.sun),
              SharePart(label: 'Dalla batteria', kwh: summary.batteryDischarge, color: colors.battery),
              SharePart(label: 'Comprata dalla rete', kwh: summary.gridImport, color: colors.grid),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductionCard extends StatelessWidget {
  const _ProductionCard({required this.summary});

  final EnergySummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = EnergyColors.of(context);
    return SectionCard(
      title: 'L\'energia dei pannelli',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Headline(
            value: formatPercent(summary.selfConsumptionRatio),
            text: 'è rimasta in casa (autoconsumo)',
          ),
          ShareBar(
            parts: [
              SharePart(label: 'Usata subito', kwh: summary.usedDirectly, color: colors.sun),
              SharePart(label: 'Messa in batteria', kwh: summary.batteryCharge, color: colors.battery),
              SharePart(label: 'Venduta alla rete', kwh: summary.gridExport, color: colors.grid),
            ],
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.value, required this.text});

  final String value;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(text),
            ],
          ),
        ),
      );
}

class _NumbersTable extends StatelessWidget {
  const _NumbersTable({required this.energy});

  final PeriodEnergy energy;

  @override
  Widget build(BuildContext context) => ExpansionTile(
        title: const Text('Vedi i numeri'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        children: [
          Table(
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              const TableRow(children: [_Cell(''), _Cell('Prodotta', isNumber: true), _Cell('Consumata', isNumber: true)]),
              for (final bucket in energy.buckets)
                TableRow(
                  children: [
                    _Cell(formatBucket(energy.period.kind, bucket.start)),
                    _Cell(formatKwh(bucket.production), isNumber: true, name: 'Prodotta'),
                    _Cell(formatKwh(bucket.slot?.consumption), isNumber: true, name: 'Consumata'),
                  ],
                ),
            ],
          ),
        ],
      );
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.isNumber = false, this.name});

  final String text;

  /// Read aloud before the number, since a screen reader does not say the column.
  final String? name;
  final bool isNumber;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Text(
          text,
          textAlign: isNumber ? TextAlign.end : TextAlign.start,
          semanticsLabel: name == null ? null : '$name $text',
        ),
      );
}
