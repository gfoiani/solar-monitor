import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../energy/period.dart';
import 'plant_repository.dart';

/// Cuts a week out of the months it touches, because FoxESS has no weekly report. A month
/// that is not in [months], or has no value, leaves its days unknown.
PeriodReading weekFromMonths(Period week, Map<Period, PeriodReading> months) => PeriodReading(
      solar: _join<List<SiteEnergyReading>>(
        months.values.map((m) => m.solar),
        (readings) => List.unmodifiable(
          readings.expand((r) => r).where((r) => !r.start.isBefore(week.start) && r.start.isBefore(week.end)),
        ),
      ),
      fox: _join<FoxReport>(
        months.values.map((m) => m.fox),
        (_) => FoxReport.pick([
          for (final day in week.buckets)
            switch (months[Period.month(day)]?.fox.value) {
              final report? => (report: report, index: Period.month(day).indexOf(day)),
              null => null,
            },
        ]),
      ),
    );

/// The first error of any part, and the age of the oldest one. With an error, the age is that
/// of the saved copies used instead, or null when a failed part had none.
SourceReading<T> _join<T extends Object>(Iterable<SourceReading<T>> parts, T Function(Iterable<T>) combine) {
  final values = parts.map((p) => p.value).nonNulls;
  final failed = parts.where((p) => p.error != null);
  final isSaved = failed.every((p) => p.value != null);
  final times = (failed.isEmpty ? parts : failed).map((p) => p.savedAt).nonNulls;
  return SourceReading(
    value: values.isEmpty ? null : combine(values),
    savedAt: times.isEmpty || !isSaved ? null : times.reduce((a, b) => a.isBefore(b) ? a : b),
    error: failed.firstOrNull?.error,
  );
}
