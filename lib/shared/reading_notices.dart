import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/data/plant_repository.dart';
import '../core/energy/period.dart';
import '../core/energy/period_energy.dart';
import 'format.dart';
import 'section_card.dart';

/// Everything the reader must know before trusting the numbers of a period.
List<Widget> periodNotices(PeriodReading reading, PeriodEnergy energy, DateTime now) {
  final gaps = energy.gaps.length;
  final knownUntil = energy.knownUntil;
  final steps = gaps == 1 ? _oneStep(energy.period.kind) : '$gaps ${_steps(energy.period.kind)}';
  final missing = energy.missingFromBuckets;
  final isLate = energy.period.isOngoing(now) &&
      knownUntil != null &&
      knownUntil.isBefore(energy.period.bucketOf(now));
  return [
    ..._sourceNotices(ApiService.solarEdge, reading.solar, whenMissing: 'la produzione non è disponibile'),
    ..._sourceNotices(ApiService.foxEss, reading.fox, whenMissing: 'consumi, rete e batteria non sono disponibili'),
    if (gaps > 0)
      energy.hasCompleteTotals
          ? NoticeCard(message: 'Nel grafico ${gaps == 1 ? 'manca' : 'mancano'} $steps, ma i totali sono completi.')
          : NoticeCard(
              isProblem: true,
              message: '${gaps == 1 ? 'Manca' : 'Mancano'} $steps: i totali sono parziali.',
            )
    else if (missing > _roundingLossKwh)
      NoticeCard(
        message: 'Nel grafico mancano almeno ${formatKwh(missing)}: FoxESS non ha registrato tutte le ore. '
            'I totali sono completi.',
      ),
    if (energy.isSumOfHours)
      const NoticeCard(message: 'Totali ricavati dalle singole ore: possono essere un po\' più bassi del reale.'),
    if (isLate) NoticeCard(message: _lateness(energy.period.kind, knownUntil)),
    if (energy.summary case final summary?
        when summary.imbalance > max(_smallImbalanceKwh, summary.consumption * _smallImbalanceRatio))
      NoticeCard(
        isProblem: true,
        message: 'I due sistemi non concordano per ${formatKwh(summary.imbalance)}: '
            'un sensore potrebbe essere assente o montato male.',
      ),
  ];
}

// FoxESS rounds every hour down to 0.1 kWh: over a day that loses about 1.2 kWh.
const _roundingLossKwh = 1.5;

const _smallImbalanceKwh = 0.5;
const _smallImbalanceRatio = 0.05;

List<Widget> _sourceNotices(ApiService service, SourceReading<Object> reading, {required String whenMissing}) {
  final error = reading.error;
  final savedAt = reading.savedAt;
  if (error != null) {
    final fallback = switch ((reading.value, savedAt)) {
      (null, _) => 'Per ora $whenMissing.',
      (_, final savedAt?) => 'Vedi i dati salvati il ${formatDayTime(savedAt)}.',
      // Part of a week: the missing days are counted on their own.
      _ => 'Vedi solo una parte dei dati.',
    };
    return [NoticeCard(isProblem: true, message: '$error $fallback')];
  }
  return [
    if (reading.value == null && savedAt == null)
      NoticeCard(message: '${service.label} non è collegato: $whenMissing.'),
  ];
}

/// [knownUntil] is the first moment that is not known.
String _lateness(PeriodKind kind, DateTime knownUntil) => switch (kind) {
      PeriodKind.day => 'Dati arrivati fino alle ${formatTime(knownUntil)}.',
      PeriodKind.week ||
      PeriodKind.month =>
        'I totali arrivano fino al ${formatDayMonth(DateTime(knownUntil.year, knownUntil.month, knownUntil.day - 1))}.',
      PeriodKind.year => 'I totali arrivano fino a ${formatPeriod(Period.month(knownUntil).previous)}.',
    };

String _steps(PeriodKind kind) => switch (kind) {
      PeriodKind.day => 'ore',
      PeriodKind.week || PeriodKind.month => 'giorni',
      PeriodKind.year => 'mesi',
    };

String _oneStep(PeriodKind kind) => switch (kind) {
      PeriodKind.day => 'un\'ora',
      PeriodKind.week || PeriodKind.month => 'un giorno',
      PeriodKind.year => 'un mese',
    };
