import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_client.dart';
import 'package:solar_monitor/core/energy/period.dart';

import '../../fixtures.dart';

const _key = 'secret-key';
final _day = DateTime(2026, 12, 31);

http.Response _ok(Object? result) => jsonResponse({'errno': 0, 'msg': 'success', 'result': result});

FoxEssClient _client(
  Future<http.Response> Function(http.Request) handler, {
  DateTime Function()? now,
  Future<void> Function(Duration)? sleep,
}) =>
    FoxEssClient(
      apiKey: _key,
      client: MockClient(handler),
      now: now,
      sleep: sleep ?? (_) async {},
    );

Matcher _throws<T extends ApiException>() =>
    throwsA(isA<T>().having((e) => e.toString(), 'text', isNot(contains(_key))));

void main() {
  test('signs requests with literal backslash separators', () async {
    late http.Request sent;
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

    await _client((r) async {
      sent = r;
      return _ok({'data': <Object>[]});
    }, now: () => now).devices();

    expect('${sent.url}', 'https://www.foxesscloud.com/op/v0/device/list');
    expect(sent.headers['token'], _key);
    expect(sent.headers['timestamp'], '1700000000000');
    expect(
      sent.headers['signature'],
      md5.convert(utf8.encode(r'/op/v0/device/list\r\nsecret-key\r\n1700000000000')).toString(),
    );
  });

  test('lists the inverters', () async {
    final devices = await _client((_) async => _ok({
          'data': [
            {'deviceSN': 'SN1', 'stationName': 'Casa', 'deviceType': 'AC1-5.0', 'hasPV': false, 'hasBattery': true},
          ],
        })).devices();

    expect(devices.single.serial, 'SN1');
    expect(devices.single.model, 'AC1-5.0');
    expect(devices.single.hasBattery, isTrue);
    expect(devices.single.hasPv, isFalse);
  });

  test('reads a day report by hour and keeps gaps null', () async {
    late Map<String, dynamic> body;
    final report = await _client((r) async {
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return _ok([
        {'variable': 'gridConsumption', 'unit': 'kWh', 'values': [0.5, null, 0.25]},
        {'variable': 'feedin', 'unit': 'kWh', 'values': List.filled(24, 0)},
        {'variable': 'loads', 'unit': 'kWh', 'values': List.filled(24, 0.1)},
      ]);
    }).report('SN1', Period.day(_day));

    expect(body, containsPair('sn', 'SN1'));
    expect(body, containsPair('dimension', 'day'));
    expect([body['year'], body['month'], body['day']], [2026, 12, 31]);
    expect(report.gridImport, hasLength(24));
    expect(report.gridImport.take(4), [0.5, null, 0.25, null]);
    expect(report.gridExport, everyElement(0));
    expect(report.batteryCharge, everyElement(isNull), reason: 'the service did not send it');
  });

  test('reads a month by day and a year by month', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = _client((r) async {
      bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
      return _ok([
        {'variable': 'feedin', 'unit': 'kWh', 'values': List.filled(31, 1)},
      ]);
    });

    final month = await client.report('SN1', Period.month(DateTime(2026, 2)));
    final year = await client.report('SN1', Period.year(DateTime(2026)));

    expect(month.gridExport, hasLength(28));
    expect(year.gridExport, hasLength(12));
    expect(bodies[0], allOf(containsPair('dimension', 'month'), containsPair('month', 2)));
    expect(bodies[0].containsKey('day'), isFalse);
    expect(bodies[1], containsPair('dimension', 'year'));
    expect(bodies[1].containsKey('month'), isFalse);
  });

  test('reads the live flows and the battery level', () async {
    late Map<String, dynamic> body;
    final live = await _client((r) async {
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return _ok([
        {
          'deviceSN': 'SN1',
          'time': '2026-12-31 12:00:00 CET+0100',
          'datas': [
            {'variable': 'SoC_1', 'value': 64},
            {'variable': 'batChargePower', 'unit': 'kW', 'value': 0.8},
            {'variable': 'batDischargePower', 'unit': 'kW', 'value': 0},
            {'variable': 'feedinPower', 'unit': 'kW', 'value': null},
          ],
        },
      ]);
    }).live('SN1');

    expect(body['sns'], ['SN1']);
    expect(live.batteryLevel, 64);
    expect(live.batteryCharge, 0.8);
    expect(live.batteryDischarge, 0);
    expect(live.gridExport, isNull);
    expect(live.gridImport, isNull);
    expect(live.time?.toUtc(), DateTime.utc(2026, 12, 31, 11));
  });

  test('reads power samples for one day', () async {
    late Map<String, dynamic> body;
    final samples = await _client((r) async {
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return _ok([
        {
          'deviceSN': 'SN1',
          'datas': [
            {
              'variable': 'meterPower2',
              'unit': 'kW',
              'data': [
                {'time': '2026-12-31 12:00:00 CET+0100', 'value': -1.2},
                {'time': '2026-12-31 12:05:00 CET+0100', 'value': null},
                {'time': '2026-12-31 12:10:00 CET+0100', 'value': 0},
              ],
            },
          ],
        },
      ]);
    }).powerSamples('SN1', 'meterPower2', _day);

    expect(samples, [-1.2, 0]);
    expect(body['begin'], _day.millisecondsSinceEpoch);
    expect(body['end'], DateTime(2027, 1, 1).millisecondsSinceEpoch - 1);
  });

  test('returns no samples for a variable the inverter does not have', () async {
    final samples = await _client((_) async => _ok([
          {'deviceSN': 'SN1', 'datas': <Object>[]},
        ])).powerSamples('SN1', 'meterPower2', _day);

    expect(samples, isEmpty);
  });

  test('waits a second between calls to the same endpoint only', () async {
    final waits = <Duration>[];
    var now = DateTime(2027);
    final client = _client(
      (r) async => r.url.path.endsWith('list') ? _ok({'data': <Object>[]}) : _ok(<Object>[]),
      now: () => now,
      sleep: (d) async {
        waits.add(d);
        now = now.add(d);
      },
    );

    await client.devices();
    await client.report('SN1', Period.day(_day));
    expect(waits, isEmpty);

    now = now.add(const Duration(milliseconds: 300));
    await client.devices();
    expect(waits.single, greaterThanOrEqualTo(const Duration(milliseconds: 700)));
  });

  test('spaces out parallel calls to the same endpoint', () async {
    final waits = <Duration>[];
    final now = DateTime(2027);
    final client = _client(
      (_) async => _ok({'data': <Object>[]}),
      now: () => now,
      sleep: (d) async => waits.add(d),
    );

    await Future.wait([client.devices(), client.devices(), client.devices()]);

    expect(waits, hasLength(2));
    expect(waits[0], greaterThanOrEqualTo(const Duration(seconds: 1)));
    expect(waits[1] - waits[0], greaterThanOrEqualTo(const Duration(seconds: 1)));
  });

  test('maps failures to clear errors', () async {
    Future<void> expectFailure(http.Response Function() reply, Matcher matcher) =>
        expectLater(_client((_) async => reply()).devices(), matcher);

    await expectFailure(() => http.Response('', 401), _throws<AuthApiException>());
    await expectFailure(() => jsonResponse({'errno': 41808, 'msg': 'x'}), _throws<AuthApiException>());
    await expectFailure(() => jsonResponse({'errno': 40400, 'msg': 'x'}), _throws<RateLimitApiException>());
    await expectFailure(() => http.Response('', 429), _throws<RateLimitApiException>());
    await expectFailure(() => jsonResponse({'errno': 40257, 'msg': 'x'}), _throws<ResponseApiException>());
    await expectFailure(() => http.Response('', 502), _throws<ResponseApiException>());
    await expectFailure(() => http.Response('<html>', 200), _throws<ResponseApiException>());
    await expectFailure(() => _ok('unexpected'), _throws<ResponseApiException>());
    await expectFailure(() => throw http.ClientException('offline'), _throws<NetworkApiException>());
    await expectFailure(() => throw const FormatException('bad header: $_key'), _throws<ResponseApiException>());
  });

  test('rejects a key that cannot go in a header, without repeating it', () {
    for (final key in ['', ' ', 'a\nb', '\u201csecret\u201d', 'secret\u200b']) {
      expect(
        () => FoxEssClient(apiKey: key, client: MockClient((_) async => http.Response('', 200))),
        throwsA(isA<ArgumentError>().having((e) => '$e', 'text', isNot(contains('secret')))),
      );
    }
  });

  test('has no weekly report to ask for', () {
    expect(
      () => _client((_) async => _ok(<Object>[])).report('SN1', Period.week(_day)),
      throwsArgumentError,
    );
  });

  test('adds up the capacity of the battery modules, signing the path alone', () async {
    late http.Request sent;
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

    final capacity = await _client((r) async {
      sent = r;
      return _ok({
        'deviceSN': 'SN1',
        'capacity': 5,
        'batteryList': [
          {'type': 'bcu', 'model': 'HV2600', 'capacity': 0},
          {'type': 'bmu', 'model': 'HV2600', 'capacity': 2600},
          {'type': 'bmu', 'model': 'HV2600', 'capacity': 2600},
        ],
      });
    }, now: () => now).capacityKwh('SN1');

    expect(capacity, 5.2);
    expect(sent.method, 'GET');
    expect('${sent.url}', 'https://www.foxesscloud.com/op/v1/device/detail?sn=SN1');
    expect(
      sent.headers['signature'],
      md5.convert(utf8.encode(r'/op/v1/device/detail\r\nsecret-key\r\n1700000000000')).toString(),
    );
  });

  test('does not guess a capacity that is missing or partial', () async {
    for (final batteries in <Object?>[
      null,
      <Object>[],
      [
        {'type': 'bcu', 'capacity': 5200},
      ],
      [
        {'type': 'bmu', 'capacity': 2600},
        {'type': 'bmu'},
      ],
      [
        {'type': 'bmu', 'capacity': 0},
      ],
      [
        {'type': 'master', 'capacity': 2900},
        {'type': 'slave', 'capacity': 2900},
      ],
    ]) {
      expect(
        await _client((_) async => _ok({'batteryList': batteries})).capacityKwh('SN1'),
        isNull,
        reason: '$batteries',
      );
    }
  });
}
