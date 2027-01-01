import 'dart:convert';

import '../api/api_exception.dart';
import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../api/sources.dart';
import '../energy/period.dart';
import '../energy/period_energy.dart';
import 'even_copies.dart';
import 'key_value_store.dart';
import 'plant_repository.dart';
import 'week_reading.dart';

export '../api/sources.dart';

// Stops screens that open in a row from spending the daily quota.
const _freshFor = Duration(minutes: 2);

// The services can complete a period late, so it is final only after this margin, and only
// if nothing is missing.
const _settlesAfter = Duration(days: 1);

// It changes only when a battery module is added.
const _capacityFreshFor = Duration(days: 1);

/// Reads the two clouds and keeps every reading, to work offline and to spare calls.
final class CloudPlantRepository implements PlantRepository {
  CloudPlantRepository({
    required this._solar,
    required this._solarId,
    required this._battery,
    required this._batteryId,
    required this._store,
    required this._now,
  });

  final SolarSource? _solar;
  final String _solarId;
  final BatterySource? _battery;
  final String _batteryId;
  final KeyValueStore _store;
  final DateTime Function() _now;

  bool _isClosed = false;

  /// From now on nothing is saved, not even the answers still on their way.
  void close() => _isClosed = true;

  @override
  Future<PeriodReading> period(Period period) => switch (period.kind) {
    PeriodKind.day => _day(period),
    PeriodKind.week => _week(period),
    PeriodKind.month || PeriodKind.year => _wholePeriod(period),
  };

  Future<PeriodReading> _day(Period day) async {
    final month = Period.month(day.start);
    final (hours, days) = await (_wholePeriod(day), _wholePeriod(month)).wait;
    return PeriodReading(solar: hours.solar, fox: hours.fox, total: _totalOf(day, hours, month, days));
  }

  static DayTotal _totalOf(Period day, PeriodReading hours, Period month, PeriodReading days) {
    final solar = _settledValue(days.solar, day);
    final fox = _settledValue(days.fox, day);
    final production =
        (solar == null ? null : sumAt(month, day.start, solar, (r) => r.production)) ??
        _sumOfHours(day, hours.solar.value);
    return DayTotal(
      production: production,
      slot: fox == null ? null : PeriodEnergy.slotAt(production, fox, month.indexOf(day.start)),
    );
  }

  /// When the month cannot be read now, its saved copy is good only if it was saved after
  /// the day had ended.
  static T? _settledValue<T extends Object>(SourceReading<T> month, Period day) {
    final savedAt = month.savedAt;
    final isSettled = month.error == null || savedAt != null && !savedAt.isBefore(day.end);
    return isSettled ? month.value : null;
  }

  /// Null unless every hour is known. SolarEdge hours, unlike those of FoxESS, are exact.
  static double? _sumOfHours(Period day, List<SiteEnergyReading>? solar) {
    if (solar == null) return null;
    final hours = day.buckets.map((b) => sumAt(day, b, solar, (r) => r.production)).toList();
    return hours.contains(null) ? null : hours.nonNulls.reduce((a, b) => a + b);
  }

  Future<PeriodReading> _week(Period week) async {
    final months = week.months.where((m) => !m.isFuture(_now())).toList();
    final readings = await Future.wait(months.map(_wholePeriod));
    return weekFromMonths(week, Map.fromIterables(months, readings));
  }

  Future<PeriodReading> _wholePeriod(Period period) async {
    final solar = _solar;
    final battery = _battery;
    final (solarReading, foxReading) = await (
      solar == null
          ? Future.value(const SourceReading<List<SiteEnergyReading>>())
          : _read(
              'solar/$_solarId/${period.key}',
              period,
              fetch: () => solar.energy(period),
              service: ApiService.solarEdge,
              hasData: (readings) => readings.any((r) => r.production != null),
              isComplete: (readings) =>
                  period.buckets.every((b) => sumAt(period, b, readings, (r) => r.production) != null),
              encode: (readings) => [for (final r in readings) r.toJson()],
              decode: SiteEnergyReading.listFromJson,
            ),
      battery == null
          ? Future.value(const SourceReading<FoxReport>())
          : _read(
              'fox/$_batteryId/${period.key}',
              period,
              fetch: () => battery.report(period),
              service: ApiService.foxEss,
              hasData: (report) => report.hasData,
              isComplete: (report) => period.buckets.every((b) => report.isKnownAt(period.indexOf(b))),
              encode: (report) => report.toSeries(),
              decode: (json) => FoxReport.fromSeries(json, length: period.length),
            ),
    ).wait;
    return withEvenCopies(period, PeriodReading(solar: solarReading, fox: foxReading));
  }

  @override
  Future<LiveReading> live() async {
    final (solar, fox) = await (
      _readLive(_solar?.livePower),
      _readLive(_battery?.live, timeOf: (live) => live.time),
    ).wait;
    return LiveReading(solar: solar, fox: fox);
  }

  @override
  Future<SourceReading<double>> batteryCapacity() async {
    final battery = _battery;
    if (battery == null) return const SourceReading();

    final key = 'fox-capacity/$_batteryId';
    final saved = await _readSaved(
      key,
      (json) => switch (json) {
        [{'kwh': final num kwh}] => kwh.toDouble(),
        _ => throw const FormatException('Not a capacity'),
      },
    );
    if (saved?.savedAt case final savedAt? when _isFresh(savedAt, _capacityFreshFor)) return saved!;

    try {
      final capacity = await battery.capacityKwh();
      final now = _now();
      if (capacity != null && !_isClosed) {
        await _save(key, now, [
          {'kwh': capacity},
        ]);
      }
      return SourceReading(value: capacity ?? saved?.value, savedAt: now);
    } on ApiException catch (e) {
      return SourceReading(value: saved?.value, savedAt: saved?.savedAt, error: e);
    }
  }

  Future<SourceReading<T>> _readLive<T extends Object>(
    Future<T?> Function()? fetch, {
    DateTime? Function(T)? timeOf,
  }) async {
    if (fetch == null) return SourceReading<T>();
    try {
      final value = await fetch();
      return SourceReading(value: value, savedAt: (value == null ? null : timeOf?.call(value)) ?? _now());
    } on ApiException catch (e) {
      return SourceReading(error: e);
    }
  }

  Future<SourceReading<T>> _read<T extends Object>(
    String key,
    Period period, {
    required ApiService service,
    required Future<T> Function() fetch,
    required bool Function(T) hasData,
    required bool Function(T) isComplete,
    required Object Function(T) encode,
    required T Function(List<Map<String, dynamic>>) decode,
  }) async {
    final saved = await _readSaved(key, decode);
    final savedValue = saved?.value;
    final savedAt = saved?.savedAt;
    if (saved != null && savedValue != null && savedAt != null) {
      final isFinal = !savedAt.isBefore(period.end.add(_settlesAfter)) && isComplete(savedValue);
      if (isFinal || _isFresh(savedAt, _freshFor)) return saved;
    }

    try {
      final value = await fetch();
      final now = _now();
      if (hasData(value)) {
        if (!_isClosed) await _save(key, now, encode(value));
      } else if (saved != null) {
        throw ResponseApiException(service, 'non ha mandato nessun dato.');
      }
      return SourceReading(value: value, savedAt: now);
    } on ApiException catch (e) {
      return SourceReading(value: savedValue, savedAt: savedAt, error: e);
    }
  }

  /// A copy that cannot be saved must not hide the answer it was made from.
  Future<void> _save(String key, DateTime now, Object data) async {
    try {
      await _store.write(key, jsonEncode({'savedAt': now.toIso8601String(), 'data': data}));
    } on StorageException {
      // The next reading asks the service again.
    }
  }

  Future<String?> _readRaw(String key) async {
    try {
      return await _store.read(key);
    } on StorageException {
      return null; // As if it had never been saved.
    }
  }

  bool _isFresh(DateTime savedAt, Duration limit) {
    final age = _now().difference(savedAt);
    return !age.isNegative && age < limit;
  }

  Future<SourceReading<T>?> _readSaved<T extends Object>(
    String key,
    T Function(List<Map<String, dynamic>>) decode,
  ) async {
    final raw = await _readRaw(key);
    if (raw == null) return null;
    try {
      return switch (jsonDecode(raw)) {
        {'savedAt': final String savedAt, 'data': final List<dynamic> data} => SourceReading(
          value: decode(data.whereType<Map<String, dynamic>>().toList()),
          savedAt: DateTime.parse(savedAt),
        ),
        _ => null,
      };
    } on FormatException {
      return null; // Damaged: it will be read and saved again.
    }
  }
}
