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

// Wide enough for "2.000" on one line.
const chartAxisWidth = 46.0;

const _barsSpace = 1.0;
const _fadedAlpha = 0.35;

/// Production next to consumption, step by step. Touching a step shows its numbers.
class EnergyChart extends StatefulWidget {
  const EnergyChart({super.key, required this.energy});

  final PeriodEnergy energy;

  @override
  State<EnergyChart> createState() => _EnergyChartState();
}

class _EnergyChartState extends State<EnergyChart> {
  DateTime? _touched;

  PeriodEnergy get energy => widget.energy;
  bool get _hasConsumption => energy.summary != null;

  @override
  void didUpdateWidget(EnergyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.energy.period != energy.period) _touched = null;
  }

  double _barWidth(double width) {
    final series = _hasConsumption ? 2 : 1;
    final slot = (width - chartAxisWidth) / energy.period.buckets.length;
    return max(1, min(_maxBarWidth, (slot - 3) / series - 1));
  }

  /// Picks the step nearest to the finger. fl_chart would take the first one within reach,
  /// which among the thin bars of a month is often the day before.
  void _touch(double x, double width) {
    if (energy.buckets.isEmpty) return;
    final barWidth = _barWidth(width);
    final groupWidth = _hasConsumption ? 2 * barWidth + _barsSpace : barWidth;
    final slot = (width - chartAxisWidth - groupWidth) / (energy.period.buckets.length - 1);
    final index = ((x - chartAxisWidth - groupWidth / 2) / slot).round();
    // Only the steps that have started.
    final bucket = energy.buckets[index.clamp(0, energy.buckets.length - 1)];
    setState(() => _touched = bucket.start);
  }

  String _reading(Formats formats) {
    final texts = formats.texts;
    final bucket = energy.buckets.where((b) => b.start == _touched).firstOrNull;
    if (bucket == null) return texts.touchChart;
    final step = formats.bucket(energy.period.kind, bucket.start);
    final produced = formats.kwh(bucket.production);
    return _hasConsumption
        ? texts.chartBoth(step, produced, formats.kwh(bucket.slot?.consumption))
        : texts.chartProduced(step, produced);
  }

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final colors = EnergyColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasConsumption) ...[
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _SeriesName(color: colors.sun, name: texts.produced),
              _SeriesName(color: colors.home, name: texts.consumed),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Text(_reading(formats), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 14),
        // The table under the chart carries the same numbers for screen readers.
        ExcludeSemantics(
          child: SizedBox(
            height: _height,
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _touch(details.localPosition.dx, box.maxWidth),
                onLongPressStart: (details) => _touch(details.localPosition.dx, box.maxWidth),
                onLongPressMoveUpdate: (details) => _touch(details.localPosition.dx, box.maxWidth),
                child: BarChart(_data(context, colors, barWidth: _barWidth(box.maxWidth))),
              ),
            ),
          ),
        ),
      ],
    );
  }

  BarChartData _data(BuildContext context, EnergyColors colors, {required double barWidth}) {
    final formats = Formats.of(context);
    final kind = energy.period.kind;
    final starts = energy.period.buckets;
    final byStart = {for (final bucket in energy.buckets) bucket.start: bucket};
    final labelStyle = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final step = _axisStep(
      [
        for (final bucket in energy.buckets) ...[bucket.production ?? 0, bucket.slot?.consumption ?? 0],
      ].fold(0.0, max),
    );

    BarChartRodData rod(DateTime start, double? value, Color color) => BarChartRodData(
      toY: value ?? 0,
      color: _touched == null || _touched == start ? color : color.withValues(alpha: _fadedAlpha),
      width: barWidth,
      borderRadius: BorderRadius.vertical(top: Radius.circular(min(4, barWidth / 2))),
    );

    return BarChartData(
      maxY: step * _axisSteps,
      alignment: BarChartAlignment.spaceBetween,
      barGroups: [
        for (final (index, start) in starts.indexed)
          BarChartGroupData(
            x: index,
            barsSpace: _barsSpace,
            barRods: [
              rod(start, byStart[start]?.production, colors.sun),
              if (_hasConsumption) rod(start, byStart[start]?.slot?.consumption, colors.home),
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
            reservedSize: chartAxisWidth,
            interval: step,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              child: Text(
                formats.number(value, step < 1 ? 1 : 0),
                softWrap: false,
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
                      child: Text(formats.axis(kind, start), style: labelStyle, textScaler: TextScaler.noScaling),
                    )
                  : const SizedBox.shrink();
            },
          ),
        ),
      ),
      barTouchData: const BarTouchData(enabled: false),
    );
  }

  static bool _isLabelled(PeriodKind kind, DateTime start) => switch (kind) {
    PeriodKind.day => start.hour % 6 == 0,
    PeriodKind.month => start.day == 1 || start.day % 5 == 0 && start.day < 30,
    PeriodKind.week || PeriodKind.year => true,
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
    children: [
      LegendDot(color: color),
      Flexible(child: Text('$name (kWh)')),
    ],
  );
}
