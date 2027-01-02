import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/solar_plant.dart';
import 'package:solar_monitor/core/energy/period.dart';

import 'solar_edge_client_test.dart' show FakeSolarEdge;

const _details = '/services/dashboard/site-details/1234/details';
const _communication = '/services/dashboard/site-details/1234/communication';
const _alerts = '/services/dashboard/alerts/sites/1234';
const _benefits = '/services/dashboard/environmental-benefits/sites/1234';
const _layout = '/services/layout/logical/generic/v2/site/1234';
const _byInverter = '/services/layout/energy/site/1234/by-inverter';
const _monthly = '/services/dashboard/comparative-energy/1234/monthly';
const _availability = '/services/dashboard/data-availability/sites/1234';

Map<String, Object?> _node(String type, {List<Object?> children = const [], Map<String, Object?> more = const {}}) => {
  'type': type,
  'children': children,
  ...more,
};

Object _layoutWith(List<Object?> optimizers) => {
  'siteStructure': _node(
    'SITE',
    more: {
      'properties': {'defaultPanelModel': 'Mono 400 W'},
    },
    children: [
      _node(
        'FOLDER',
        children: [
          _node(
            'INVERTER',
            more: {
              'serial': 'INV-1',
              'properties': {'model': 'SE4000H-RW000BNN4', 'maxActivePower': 4000.0},
            },
            children: [_node('STRING', children: optimizers)],
          ),
        ],
      ),
    ],
  ),
};

Object? _optimizer(int number) =>
    _node('OPTIMIZER', more: {'serial': 'OPT-$number', 'displayOrder': '1.0.$number', 'name': 'Optimizer 1.0.$number'});

final _pages = <String, Object?>{
  _details: {'peakPower': 5.25, 'installationDate': '2021-05-14T00:00:00+01:00', 'address': 'Via Segreta 1'},
  _communication: {'connectivityStatus': 'ONLINE', 'active': true},
  _alerts: {'totalAlertsCount': 0, 'topAlerts': <Object>[]},
  _benefits: {'lifetimeCO2EmissionSaved': 7421.638, 'internationalSystemUnit': 'metric'},
  _layout: _layoutWith([_optimizer(1), _optimizer(2), _optimizer(10)]),
};

FakeSolarEdge _server([Map<String, Object?> changes = const {}]) => FakeSolarEdge(pages: {..._pages, ...changes});

void main() {
  group('the plant', () {
    test('reads what it is made of and how it is doing', () async {
      final plant = await _server().client().plant();

      expect(plant.peakPowerKw, 5.25);
      expect(plant.installedOn, DateTime(2021, 5, 14), reason: 'the day there, whatever the time zone here');
      expect(plant.panelCount, 3);
      expect(plant.panelModel, 'Mono 400 W');
      expect(plant.inverters, [(model: 'SE4000H', powerKw: 4.0)]);
      expect(plant.co2SavedKg, 7421.638);
      expect(plant.isOnline, isTrue);
      expect(plant.alertCount, 0);
    });

    test('asks for the panels, which SolarEdge leaves out of the layout by itself', () async {
      final server = _server();
      await server.client().plant();

      expect(server.last(_layout).url.queryParameters, {'include-optimizers': 'true'});
    });

    test('one page that fails leaves only its own values unknown', () async {
      final plant = await _server({_alerts: 500, _layout: 404, _benefits: 403}).client().plant();

      expect(plant.peakPowerKw, 5.25);
      expect(plant.isOnline, isTrue);
      expect(plant.alertCount, isNull, reason: 'not the same as no alerts');
      expect(plant.panelCount, isNull);
      expect(plant.inverters, isEmpty);
      expect(plant.co2SavedKg, isNull);
    });

    test('pages that are off limits cost one more login at most', () async {
      final server = _server({_alerts: 403, _layout: 403, _benefits: 403, _communication: 403});
      final client = server.client();

      await client.plant();
      await client.plant();

      expect(server.count('/oauth2/token'), lessThanOrEqualTo(2));
    });

    test('fails when the main page does', () async {
      await expectLater(_server({_details: 500}).client().plant(), throwsA(isA<ApiException>()));
    });

    test('does not take pounds for kilograms', () async {
      final plant = await _server({
        _benefits: {'lifetimeCO2EmissionSaved': 15000, 'internationalSystemUnit': 'imperial'},
      }).client().plant();

      expect(plant.co2SavedKg, isNull);
    });

    test('an inverter that does not answer is offline', () async {
      final plant = await _server({
        _communication: {'connectivityStatus': 'OFFLINE'},
        _alerts: {'totalAlertsCount': 2},
      }).client().plant();

      expect(plant.isOnline, isFalse);
      expect(plant.alertCount, 2);
    });

    test('comes back the same from storage, without serial numbers', () async {
      final json = (await _server().client().plant()).toJson();
      final copy = SolarPlant.fromJson(json);

      expect(copy.toJson(), json);
      expect(copy.inverters, [(model: 'SE4000H', powerKw: 4.0)]);
      expect(copy.installedOn, DateTime(2021, 5, 14));
      expect('$json', isNot(anyOf(contains('INV-1'), contains('OPT-'), contains('Segreta'))));
    });
  });

  group('the panels', () {
    Object answer(List<Object?> optimizers) => {
      'inverters': [
        {'serial': 'INV-1', 'optimizers': optimizers},
      ],
    };
    Object? energy(int number, Object? value, {String unit = 'watt-hour'}) => {
      'serial': 'OPT-$number',
      'energy': {'value': value, 'unit': unit},
    };

    test('reads the energy of each one, by its position', () async {
      final server = _server({
        _byInverter: answer([energy(10, 380000), energy(1, 390500.0)]),
      });

      final panels = await server.client(now: () => DateTime(2026, 7, 15)).panels(Period.month(DateTime(2026, 7)));

      expect({for (final p in panels) p.name: p.kwh}, {'1.0.1': 390.5, '1.0.2': null, '1.0.10': 380});
      final query = server.last(_byInverter).url.queryParametersAll;
      expect(query['inverter-serials'], ['INV-1']);
      expect(
        [query['start-date'], query['end-date']],
        [
          ['2026-07-01'],
          ['2026-07-15'],
        ],
      );
    });

    test('a unit it does not know is not guessed', () async {
      final server = _server({
        _byInverter: answer([energy(1, 390, unit: 'something')]),
      });

      expect((await server.client().panels(Period.year(DateTime(2026)))).first.kwh, isNull);
    });

    test('asks for the layout once', () async {
      final server = _server({
        _byInverter: answer([energy(1, 1000)]),
      });
      final client = server.client();

      await client.panels(Period.year(DateTime(2025)));
      await client.panels(Period.year(DateTime(2026)));

      expect(server.count(_layout), 1);
    });

    test('shares the layout with the plant when both are asked together', () async {
      final server = _server({
        _byInverter: answer([energy(1, 1000)]),
      });
      final client = server.client();

      await (client.plant(), client.panels(Period.year(DateTime(2026)))).wait;
      await client.plant();

      expect(server.count(_layout), 1);
    });

    test('a plant without optimizers has nothing to compare', () async {
      final server = _server({_layout: _layoutWith(const [])});

      expect(await server.client().panels(Period.year(DateTime(2026))), isEmpty);
      expect(server.count(_byInverter), 0);
    });
  });

  group('the years', () {
    final monthly = {
      for (final name in ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'])
        '${name}EnergyByYears': [
          {'year': 2025, 'value': 100000.0},
          {'year': 2026, 'value': name == 'mar' ? null : 200000},
        ],
      'janEstimationThisYear': null,
    };

    test('reads every month in kWh, and where the readings begin', () async {
      final history = await _server({
        _monthly: monthly,
        _availability: {'productionDataAvailableFrom': '2025-02-25'},
      }).client().productionHistory();

      expect(history.since, DateTime(2025, 2, 25));
      expect(history.months, hasLength(24));
      expect(history.months[DateTime(2025, 12)], 100);
      expect(history.months[DateTime(2026, 3)], isNull);
    });

    test('fails when it cannot tell where the readings begin', () async {
      for (final page in <Object?>[
        {'productionDataAvailableFrom': null},
        500,
      ]) {
        final client = _server({_monthly: monthly, _availability: page}).client();
        await expectLater(client.productionHistory(), throwsA(isA<ApiException>()));
      }
    });

    test('fails on an answer it does not recognize', () async {
      final client = _server({
        _monthly: {'something': 'else'},
        _availability: {'productionDataAvailableFrom': '2025-02-25'},
      }).client();

      await expectLater(client.productionHistory(), throwsA(isA<ApiException>()));
    });
  });
}
