import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/fox_ess/battery_plant.dart';
import 'package:solar_monitor/core/api/fox_ess/fox_ess_client.dart';

import '../../fixtures.dart';

const _module = {'type': 'slave', 'model': 'HV2600', 'capacity': 2560, 'batterySN': 'BAT-SN'};

Map<String, Object?> _detail({Object? status = 1, List<Object?>? batteries}) => {
  'deviceType': 'AC1-3.0-E',
  'deviceSN': 'SN1',
  'capacity': 3.0,
  'status': status,
  'batteryList':
      batteries ??
      [
        {'type': 'master', 'model': 'HV2600'},
        for (var i = 0; i < 4; i++) _module,
      ],
};

/// Answers by path. What is missing fails.
FoxEssClient _client(Map<String, Object?> results, {List<String>? asked}) => FoxEssClient(
  apiKey: 'secret-key',
  sleep: (_) async {},
  client: MockClient((request) async {
    asked?.add('${request.method} ${request.url.path}');
    return results.containsKey(request.url.path)
        ? jsonResponse({'errno': 0, 'result': results[request.url.path]})
        : http.Response('', 500);
  }),
);

const _detailPath = '/op/v1/device/detail';
const _socPath = '/op/v0/device/battery/soc/get';
const _realPath = '/op/v1/device/real/query';

Object _real(Object? cycles, Object? faults) => [
  {
    'datas': [
      {'variable': 'batCycleCount', 'value': cycles},
      {'variable': 'currentFaultCount', 'value': faults},
    ],
  },
];

void main() {
  test('reads what the battery is made of and how it is doing', () async {
    final asked = <String>[];
    final plant = await _client({
      _detailPath: _detail(),
      _socPath: {'minSoc': 15, 'minSocOnGrid': 10},
      _realPath: _real('321', '0'),
    }, asked: asked).plant('SN1');

    expect(plant.inverterModel, 'AC1-3.0-E');
    expect(plant.inverterPowerKw, 3);
    expect(plant.status, FoxStatus.online);
    expect(plant.faultCount, 0);
    expect(plant.capacityKwh, 10.24);
    expect(plant.moduleModel, 'HV2600');
    expect(plant.moduleCount, 4);
    expect(plant.minChargePercent, 10);
    expect(plant.cycles, 321, reason: 'FoxESS sends it as text');
    expect(asked, unorderedEquals(['GET $_detailPath', 'GET $_socPath', 'POST $_realPath']), reason: 'read only');
  });

  test('knows a fault and a missing connection', () async {
    Future<FoxStatus?> statusOf(Object? status, {Object? faults = '0'}) async =>
        (await _client({_detailPath: _detail(status: status), _realPath: _real(null, faults)}).plant('SN1')).status;

    expect(await statusOf(2), FoxStatus.fault);
    expect(await statusOf(3), FoxStatus.offline);
    expect(await statusOf(3, faults: '1'), FoxStatus.offline, reason: 'the last fault it sent may be over');
    expect(await statusOf(1, faults: '1'), FoxStatus.fault);
    expect(await statusOf(9), isNull);
    expect(await statusOf(null), isNull);
  });

  test('a call that fails leaves only its own values unknown', () async {
    final plant = await _client({_detailPath: _detail()}).plant('SN1');

    expect(plant.capacityKwh, 10.24);
    expect(plant.cycles, isNull);
    expect(plant.minChargePercent, isNull);
    expect(plant.status, FoxStatus.online);
    expect(plant.faultCount, isNull, reason: 'not the same as no faults');
  });

  test('fails when the main call does', () async {
    await expectLater(_client({_socPath: <String, Object>{}}).plant('SN1'), throwsA(isA<ApiException>()));
  });

  test('zero cycles are not a count', () async {
    final plant = await _client({_detailPath: _detail(), _realPath: _real('0', null)}).plant('SN1');

    expect(plant.cycles, isNull, reason: 'like the battery health, 0 means that it is not reported');
  });

  test('modules of different kinds are counted without a model', () async {
    final plant = await _client({
      _detailPath: _detail(
        batteries: [
          _module,
          {..._module, 'model': 'HV2900'},
        ],
      ),
    }).plant('SN1');

    expect(plant.moduleCount, 2);
    expect(plant.moduleModel, isNull);
  });

  test('comes back the same from storage, without serial numbers', () async {
    final json = (await _client({
      _detailPath: _detail(),
      _socPath: {'minSocOnGrid': 10},
      _realPath: _real('321', '0'),
    }).plant('SN1')).toJson();

    expect(BatteryPlant.fromJson(json).toJson(), json);
    expect(BatteryPlant.fromJson(json).status, FoxStatus.online);
    expect('$json', isNot(contains('SN')));
  });
}
