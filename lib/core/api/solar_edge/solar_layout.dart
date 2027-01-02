import '../../energy/panel_comparison.dart';
import 'solar_plant.dart';

const _wattsPerKw = 1000;

/// How the plant is wired: inverters, and the panels behind each one.
final class SolarLayout {
  const SolarLayout._({
    required this.inverterSerials,
    required this.inverters,
    required this.panelModel,
    required this._names,
  });

  /// Null for an answer that does not hold a plant.
  static SolarLayout? fromJson(Map<String, dynamic> json) {
    final site = json['siteStructure'];
    if (site is! Map<String, dynamic>) return null;
    final nodes = _walk(site).toList();
    final inverters = nodes.where((n) => n['type'] == 'INVERTER').toList();
    final optimizers = nodes.where((n) => n['type'] == 'OPTIMIZER').toList();
    return SolarLayout._(
      panelModel: switch (site['properties']) {
        {'defaultPanelModel': final Object model} => readText(model),
        _ => null,
      },
      inverterSerials: List.unmodifiable([for (final node in inverters) ?readText(node['serial'])]),
      inverters: List.unmodifiable([for (final node in inverters) ?_inverter(node['properties'])]),
      names: Map.unmodifiable({
        for (final (index, node) in optimizers.indexed)
          ?readText(node['serial']): readText(node['displayOrder']) ?? '${index + 1}',
      }),
    );
  }

  final List<String> inverterSerials;
  final List<SolarInverter> inverters;
  final String? panelModel;

  /// The position of each panel, by the serial number of its optimizer.
  final Map<String, String> _names;

  int? get panelCount => _names.isEmpty ? null : _names.length;

  /// The energy of every panel, from the answer about the inverters. Those that the answer
  /// leaves out stay unknown.
  List<PanelEnergy> panelsFrom(List<dynamic> inverters) {
    final energies = {
      for (final inverter in inverters)
        if (inverter case {'optimizers': final List<dynamic> optimizers})
          for (final optimizer in optimizers)
            if (optimizer case {'serial': final String serial}) serial: _kwh(optimizer['energy']),
    };
    return List.unmodifiable([
      for (final MapEntry(:key, :value) in _names.entries) PanelEnergy(name: value, kwh: energies[key]),
    ]);
  }

  static double? _kwh(Object? energy) => switch (energy) {
    {'value': final num value, 'unit': 'watt-hour'} => value / _wattsPerKw,
    _ => null,
  };

  static Iterable<Map<String, dynamic>> _walk(Map<String, dynamic> node) sync* {
    yield node;
    if (node['children'] case final List<dynamic> children) {
      for (final child in children.whereType<Map<String, dynamic>>()) {
        yield* _walk(child);
      }
    }
  }

  /// The model without the order code that follows it, as in SE4000H-RW000BNN4.
  static SolarInverter? _inverter(Object? properties) => switch (properties) {
    {'model': final String model} when model.isNotEmpty => (
      model: model.split('-').first,
      powerKw: switch (properties['maxActivePower']) {
        final num watts when watts > 0 => watts / _wattsPerKw,
        _ => null,
      },
    ),
    _ => null,
  };
}
