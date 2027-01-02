import 'dart:convert';

import '../api/api_exception.dart';
import '../api/fox_ess/battery_plant.dart';
import '../api/fox_ess/fox_ess_models.dart';
import '../api/solar_edge/site_energy_reading.dart';
import '../api/solar_edge/solar_plant.dart';
import '../api/sources.dart';
import '../energy/panel_comparison.dart';
import '../energy/period.dart';
import '../energy/period_energy.dart';
import '../energy/production_history.dart';
import 'even_copies.dart';
import 'key_value_store.dart';
import 'plant_repository.dart';
import 'week_reading.dart';

export '../api/sources.dart';

// Stops screens that open in a row from spending the daily quota.
const _freshFor = Duration(minutes: 2);

// The services can complete a period late, so a copy is settled only after this margin, and
// only if nothing is missing.
const _settlesAfter = Duration(days: 1);

// They can also correct one that looked complete. Later than this it is final: FoxESS drops
// the hours of old days, and asking again could only lose them.
const _correctedWithin = Duration(days: 30);
const _correctionsCheckedEvery = Duration(days: 1);

// It changes only when a battery module is added.
const _capacityFreshFor = Duration(days: 1);

// What the plant is made of changes slowly, and takes several calls to read.
const _detailsFreshFor = Duration(minutes: 15);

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

  /// What the keys of everything saved for a service start with.
  static String keyPrefixOf(ApiService service) => switch (service) {
    ApiService.solarEdge => 'solar',
    ApiService.foxEss => 'fox',
  };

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
  Future<SourceReading<double>> batteryCapacity() => _readDetail(
    'fox-capacity/$_batteryId',
    _battery?.capacityKwh,
    service: ApiService.foxEss,
    freshFor: _capacityFreshFor,
    encode: (kwh) => [
      {'kwh': kwh},
    ],
    decode: (json) => switch (json) {
      [{'kwh': final num kwh}] => kwh.toDouble(),
      _ => throw const FormatException('Not a capacity'),
    },
  );

  @override
  Future<PlantDetails> details() async {
    final (solar, battery) = await (
      _readDetail(
        'solar-plant/$_solarId',
        _solar?.plant,
        service: ApiService.solarEdge,
        complete: (plant, older) => plant.completedFrom(older),
        encode: (plant) => [plant.toJson()],
        decode: (json) => SolarPlant.fromJson(_single(json)),
      ),
      _readDetail(
        'fox-plant/$_batteryId',
        _battery?.plant,
        service: ApiService.foxEss,
        encode: (plant) => [plant.toJson()],
        decode: (json) => BatteryPlant.fromJson(_single(json)),
      ),
    ).wait;
    return PlantDetails(solar: solar, battery: battery);
  }

  static Map<String, dynamic> _single(List<Map<String, dynamic>> json) =>
      json.length == 1 ? json.single : throw const FormatException('Not one object');

  @override
  Future<SourceReading<List<PanelEnergy>>> panels(Period period) {
    final solar = _solar;
    final isSettled = !_now().isBefore(period.end.add(_settlesAfter));
    return _readDetail(
      'solar-panels/$_solarId/${period.key}',
      solar == null ? null : () => solar.panels(period),
      service: ApiService.solarEdge,
      hasData: (panels) => panels.any((p) => p.kwh != null),
      freshFor: isSettled ? _correctionsCheckedEvery : _detailsFreshFor,
      encode: (panels) => [for (final panel in panels) panel.toJson()],
      decode: PanelEnergy.listFromJson,
    );
  }

  @override
  Future<SourceReading<ProductionHistory>> productionHistory() => _readDetail(
    'solar-years/$_solarId',
    _solar?.productionHistory,
    service: ApiService.solarEdge,
    encode: (history) => history.toJson(),
    decode: ProductionHistory.fromJson,
  );

  /// A value that is asked again only once its copy is older than [freshFor]. An answer
  /// that fails [hasData] never replaces a copy, and [complete] can add to it what only the
  /// copy knows.
  Future<SourceReading<T>> _readDetail<T extends Object>(
    String key,
    Future<T?> Function()? fetch, {
    required ApiService service,
    required Object Function(T) encode,
    required T Function(List<Map<String, dynamic>>) decode,
    bool Function(T)? hasData,
    T Function(T value, T? saved)? complete,
    Duration freshFor = _detailsFreshFor,
  }) async {
    if (fetch == null) return SourceReading<T>();
    final saved = await _readSaved(key, decode);
    if (saved != null && _isFresh(saved.savedAt, freshFor)) return saved.reading;

    try {
      final answer = await fetch();
      final now = _now();
      if (answer == null) return SourceReading(value: saved?.value, savedAt: now);
      if (!(hasData?.call(answer) ?? true)) {
        if (saved != null) throw ResponseApiException(service, ApiFailure.noData);
        return SourceReading(value: answer, savedAt: now);
      }
      final value = complete?.call(answer, saved?.value) ?? answer;
      if (!_isClosed) await _save(key, now, encode(value));
      return SourceReading(value: value, savedAt: now);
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
    final settledAt = period.end.add(_settlesAfter);
    if (saved != null && !saved.savedAt.isBefore(settledAt) && isComplete(saved.value)) {
      return _readCorrections(key, period, saved, fetch: fetch, isComplete: isComplete, encode: encode);
    }
    if (saved != null && _isFresh(saved.savedAt, _freshFor)) return saved.reading;

    try {
      final value = await fetch();
      final now = _now();
      if (hasData(value)) {
        if (!_isClosed) await _save(key, now, encode(value));
      } else if (saved != null) {
        throw ResponseApiException(service, ApiFailure.noData);
      }
      return SourceReading(value: value, savedAt: now);
    } on ApiException catch (e) {
      return SourceReading(value: saved?.value, savedAt: saved?.savedAt, error: e);
    }
  }

  /// The [saved] copy is whole: nothing that goes wrong here is worth an alarm, nor a second
  /// try before tomorrow.
  Future<SourceReading<T>> _readCorrections<T extends Object>(
    String key,
    Period period,
    _SavedCopy<T> saved, {
    required Future<T> Function() fetch,
    required bool Function(T) isComplete,
    required Object Function(T) encode,
  }) async {
    final now = _now();
    final isFinal = !now.isBefore(period.end.add(_correctedWithin));
    if (isFinal || _isFresh(saved.checkedAt, _correctionsCheckedEvery)) return saved.reading;

    T? corrected;
    try {
      final value = await fetch();
      if (isComplete(value)) corrected = value;
    } on ApiException {
      // The saved copy stays.
    }
    final reading = corrected == null ? saved.reading : SourceReading(value: corrected, savedAt: now);
    if (!_isClosed) await _save(key, reading.savedAt!, encode(reading.value!), checkedAt: now);
    return reading;
  }

  /// A copy that cannot be saved must not hide the answer it was made from.
  Future<void> _save(String key, DateTime savedAt, Object data, {DateTime? checkedAt}) async {
    try {
      await _store.write(
        key,
        jsonEncode({'savedAt': savedAt.toIso8601String(), 'checkedAt': ?checkedAt?.toIso8601String(), 'data': data}),
      );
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

  Future<_SavedCopy<T>?> _readSaved<T extends Object>(String key, T Function(List<Map<String, dynamic>>) decode) async {
    final raw = await _readRaw(key);
    if (raw == null) return null;
    try {
      return switch (jsonDecode(raw)) {
        {'savedAt': final String savedAt, 'data': final List<dynamic> data} && final Map<String, dynamic> copy =>
          _SavedCopy(
            value: decode(data.whereType<Map<String, dynamic>>().toList()),
            savedAt: DateTime.parse(savedAt),
            checkedAt: DateTime.parse(switch (copy['checkedAt']) {
              final String checkedAt => checkedAt,
              _ => savedAt,
            }),
          ),
        _ => null,
      };
    } on FormatException {
      return null; // Damaged: it will be read and saved again.
    }
  }
}

final class _SavedCopy<T extends Object> {
  const _SavedCopy({required this.value, required this.savedAt, required this.checkedAt});

  final T value;
  final DateTime savedAt;

  /// When the service was last asked for corrections, whatever came of it.
  final DateTime checkedAt;

  SourceReading<T> get reading => SourceReading(value: value, savedAt: savedAt);
}
