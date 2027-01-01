import '../../core/api/api_exception.dart';
import '../../core/data/plant_repository.dart';
import '../../core/energy/live_flow.dart';
import '../../shared/failure_texts.dart';
import '../../shared/format.dart';

// The inverter reports about every 5 minutes: after three missed reports it is not "now".
const _currentFor = Duration(minutes: 15);

LiveFlow liveFlowOf(LiveReading? reading, DateTime now) {
  final fox = _current(reading?.fox, now);
  return LiveFlow(
    production: _current(reading?.solar, now),
    gridImport: fox?.gridImport,
    gridExport: fox?.gridExport,
    batteryCharge: fox?.batteryCharge,
    batteryDischarge: fox?.batteryDischarge,
    batteryLevel: fox?.batteryLevel,
  );
}

/// Why some live values are missing, one sentence for each service.
List<String> liveProblems(LiveReading? reading, DateTime now, Formats formats) => reading == null
    ? const []
    : [
        ..._problem(ApiService.solarEdge, reading.solar, now, formats),
        ..._problem(ApiService.foxEss, reading.fox, now, formats),
      ];

Iterable<String> _problem(ApiService service, SourceReading<Object> source, DateTime now, Formats formats) sync* {
  final savedAt = source.savedAt;
  if (source.error case final error?) {
    yield describeApiFailure(error, formats.texts);
  } else if (source.value != null && savedAt != null && _isOld(savedAt, now)) {
    yield formats.texts.liveStale(service.label, formats.dayTime(savedAt));
  }
}

T? _current<T extends Object>(SourceReading<T>? source, DateTime now) {
  final savedAt = source?.savedAt;
  return savedAt != null && _isOld(savedAt, now) ? null : source?.value;
}

bool _isOld(DateTime savedAt, DateTime now) => now.difference(savedAt) > _currentFor;
