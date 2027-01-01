import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ChartSeries { production, consumption }

/// The series left out of the charts, null when both are shown. One choice for every chart,
/// so that it survives a change of period.
final hiddenSeriesProvider = NotifierProvider<HiddenSeriesNotifier, ChartSeries?>(HiddenSeriesNotifier.new);

/// Holds one series at most: a chart with none of them would only look broken. Hiding the
/// one left shows the other again.
class HiddenSeriesNotifier extends Notifier<ChartSeries?> {
  @override
  ChartSeries? build() => null;

  void toggle(ChartSeries series) => state = state == series ? null : series;
}
