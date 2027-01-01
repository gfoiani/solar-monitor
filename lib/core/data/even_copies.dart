import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../energy/period.dart';
import 'plant_repository.dart';

// Copies read this close to each other tell the same story about what was still going on.
const _sameMoment = Duration(minutes: 5);

/// Forgets what the older of two copies says about the steps that were not over when it was
/// saved. Half a day of sales joined with a whole day of production would turn into
/// consumption that never happened.
PeriodReading withEvenCopies(Period period, PeriodReading reading) {
  final PeriodReading(:solar, :fox) = reading;
  final solarAt = solar.savedAt;
  final foxAt = fox.savedAt;
  final solarValue = solar.value;
  final foxValue = fox.value;
  if (solarAt == null || foxAt == null || solarValue == null || foxValue == null) return reading;
  if (solarAt.difference(foxAt).abs() <= _sameMoment) return reading;

  return solarAt.isBefore(foxAt)
      ? PeriodReading(solar: solar.withValue(_solarUntil(solarAt, period, solarValue)), fox: fox)
      : PeriodReading(solar: solar, fox: fox.withValue(_foxUntil(foxAt, period, foxValue)));
}

bool _wasOver(Period period, DateTime bucket, DateTime moment) => !period.endOf(bucket).isAfter(moment);

List<SiteEnergyReading> _solarUntil(DateTime moment, Period period, List<SiteEnergyReading> readings) =>
    List.unmodifiable(readings.where((r) => _wasOver(period, period.bucketOf(r.start), moment)));

FoxReport _foxUntil(DateTime moment, Period period, FoxReport report) {
  final known = {
    for (final bucket in period.buckets)
      if (_wasOver(period, bucket, moment)) period.indexOf(bucket),
  };
  return FoxReport.pick([
    for (var i = 0; i < period.length; i++) known.contains(i) ? (report: report, index: i) : null,
  ]);
}
