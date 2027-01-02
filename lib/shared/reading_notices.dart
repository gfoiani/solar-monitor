import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/data/plant_repository.dart';
import '../core/energy/period.dart';
import '../core/energy/period_energy.dart';
import 'failure_texts.dart';
import 'format.dart';
import 'section_card.dart';

/// Everything the reader must know before trusting the numbers of a period.
List<Widget> periodNotices(PeriodReading reading, PeriodEnergy energy, DateTime now, Formats formats) {
  final texts = formats.texts;
  final gaps = energy.gaps.length;
  final knownUntil = energy.knownUntil;
  final step = _stepName(energy.period.kind);
  final missing = energy.missingFromBuckets;
  final isLate = energy.period.isOngoing(now) && knownUntil != null && knownUntil.isBefore(energy.period.bucketOf(now));
  return [
    ...sourceNotices(
      reading.solar,
      formats,
      whenMissing: texts.solarUnavailable,
      whenNotConnected: texts.solarNotConnected,
    ),
    ...sourceNotices(reading.fox, formats, whenMissing: texts.foxUnavailable, whenNotConnected: texts.foxNotConnected),
    if (gaps > 0)
      energy.hasCompleteTotals
          ? NoticeCard(message: texts.gapsInChart(step, gaps))
          : NoticeCard(isProblem: true, message: texts.gapsInTotals(step, gaps))
    else if (missing > _roundingLossKwh)
      NoticeCard(message: texts.chartLoses(formats.kwh(missing))),
    if (energy.isSumOfHours) NoticeCard(message: texts.totalsFromHours),
    if (isLate) NoticeCard(message: _lateness(energy.period.kind, knownUntil, formats)),
    if (energy.summary case final summary?
        when summary.imbalance > max(_smallImbalanceKwh, summary.consumption * _smallImbalanceRatio))
      NoticeCard(isProblem: true, message: texts.systemsDisagree(formats.kwh(summary.imbalance))),
  ];
}

// FoxESS rounds every hour down to 0.1 kWh: over a day that loses about 1.2 kWh.
const _roundingLossKwh = 1.5;

const _smallImbalanceKwh = 0.5;
const _smallImbalanceRatio = 0.05;

/// What went wrong with one service, or that it is not connected.
List<Widget> sourceNotices(
  SourceReading<Object> reading,
  Formats formats, {
  required String whenMissing,
  required String whenNotConnected,
}) {
  final texts = formats.texts;
  final error = reading.error;
  final savedAt = reading.savedAt;
  if (error != null) {
    final fallback = switch ((reading.value, savedAt)) {
      (null, _) => whenMissing,
      (_, final savedAt?) => texts.savedData(formats.dayTime(savedAt)),
      // Part of a week: the missing days are counted on their own.
      _ => texts.partialData,
    };
    return [NoticeCard(isProblem: true, message: '${describeApiFailure(error, texts)} $fallback')];
  }
  return [if (reading.value == null && savedAt == null) NoticeCard(message: whenNotConnected)];
}

/// [knownUntil] is the first moment that is not known.
String _lateness(PeriodKind kind, DateTime knownUntil, Formats formats) => switch (kind) {
  PeriodKind.day => formats.texts.knownUntilHour(formats.time(knownUntil)),
  PeriodKind.week || PeriodKind.month => formats.texts.knownUntilDay(
    formats.dayMonth(DateTime(knownUntil.year, knownUntil.month, knownUntil.day - 1)),
  ),
  PeriodKind.year => formats.texts.knownUntilMonth(formats.period(Period.month(knownUntil).previous)),
};

/// The names that the translations choose their words by.
String _stepName(PeriodKind kind) => switch (kind) {
  PeriodKind.day => 'hour',
  PeriodKind.week || PeriodKind.month => 'day',
  PeriodKind.year => 'month',
};
