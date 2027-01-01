import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../core/energy/period.dart';
import '../core/energy/period_energy.dart';
import 'energy_colors.dart';
import 'format.dart';
import 'share_bar.dart';

const _height = 200.0;
const _maxBarWidth = 10.0;
const _axisWidth = 38.0;

/// Production next to consumption, step by step. Touching a step shows its numbers.
class EnergyChart extends StatelessWidget {
  const EnergyChart({super.key, required this.energy});

  final PeriodEnergy energy;

  @override
  Widget build(BuildContext context) {
    final colors = EnergyColors.of(context);
    final hasConsumption = energy.summary != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasConsumption) ...[
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _SeriesName(color: colors.sun, name: 'Prodotta'),
              _SeriesName(color: colors.home, name: 'Consumata'),
            ],
          ),
          const SizedBox(height: 14),
        ],
        // The table under the chart carries the same numbers for screen readers.
        ExcludeSemantics(
          child: SizedBox(
            height: _height,
            child: LayoutBuilder(
              builder: (context, box) => BarChart(
                _data(context, colors, hasConsumption: hasConsumption, width: box.maxWidth),
              ),
            ),
          ),
        ),
      ],
    );
  }

  BarChartData _data(BuildContext context, EnergyColors colors, {required bool hasConsumption, required double width}) {
    final kind = energy.period.kind;
    final starts = energy.period.buckets;
    final byStart = {for (final bucket in energy.buckets) bucket.start: bucket};
    final series = hasConsumption ? 2 : 1;
    final barWidth = min(_maxBarWidth, ((width - _axisWidth) / starts.length - 3) / series - 1);
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    final step = _axisStep([
      for (final bucket in energy.buckets) ...[bucket.production ?? 0, bucket.slot?.consumption ?? 0],
    ].fold(0.0, max));

    BarChartRodData rod(double? value, Color color) => BarChartRodData(
          toY: value ?? 0,
          color: color,
          width: max(1, barWidth),
          borderRadius: BorderRadius.vertical(top: Radius.circular(min(4, max(1, barWidth) / 2))),
        );

    return BarChartData(
      maxY: step * _axisSteps,
      alignment: BarChartAlignment.spaceBetween,
      barGroups: [
        for (final (index, start) in starts.indexed)
          BarChartGroupData(
            x: index,
            barsSpace: 1,
            barRods: [
              rod(byStart[start]?.production, colors.sun),
              if (hasConsumption) rod(byStart[start]?.slot?.consumption, colors.home),
            ],
          ),
      ],
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: step,
        getDrawingHorizontalLine: (_) => FlLine(color: colors.gridLine, strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: _axisWidth,
            interval: step,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              child: Text(
                formatNumber(value, step < 1 ? 1 : 0),
                style: labelStyle,
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            getTitlesWidget: (value, meta) {
              final start = starts[value.toInt()];
              return _isLabelled(kind, start)
                  ? SideTitleWidget(
                      meta: meta,
                      child: Text(formatAxis(kind, start), style: labelStyle, textScaler: TextScaler.noScaling),
                    )
                  : const SizedBox.shrink();
            },
          ),
        ),
      ),
      barTouchData: BarTouchData(
        touchExtraThreshold: const EdgeInsets.symmetric(horizontal: 6, vertical: _height),
        touchTooltipData: BarTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) => Theme.of(context).colorScheme.inverseSurface,
          getTooltipItem: (group, _, _, rodIndex) {
            final bucket = byStart[starts[group.x]];
            final value = rodIndex == 0 ? bucket?.production : bucket?.slot?.consumption;
            final name = rodIndex == 0 ? 'Prodotta' : 'Consumata';
            return BarTooltipItem(
              '${formatBucket(kind, starts[group.x])}\n$name: ${formatKwh(value)}',
              TextStyle(color: Theme.of(context).colorScheme.onInverseSurface),
            );
          },
        ),
      ),
    );
  }

  static bool _isLabelled(PeriodKind kind, DateTime start) => switch (kind) {
        PeriodKind.day => start.hour % 6 == 0,
        PeriodKind.month => start.day == 1 || start.day % 5 == 0 && start.day < 30,
        PeriodKind.year => true,
      };
}

const _axisSteps = 4;

/// The smallest round step (1, 2 or 5 times a power of ten) that fits [highest] in
/// [_axisSteps] steps.
double _axisStep(double highest) {
  final raw = max(highest, 0.4) / _axisSteps;
  final power = pow(10, (log(raw) / ln10).floor()).toDouble();
  return [1, 2, 5, 10].map((m) => m * power).firstWhere((s) => s >= raw - 1e-9);
}

class _SeriesName extends StatelessWidget {
  const _SeriesName({required this.color, required this.name});

  final Color color;
  final String name;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [LegendDot(color: color), Flexible(child: Text('$name (kWh)'))],
      );
}
