import '../../core/energy/live_flow.dart';

// Below this, in kW, a reading is meter noise.
const _noiseKw = 0.05;

/// What the plant is doing, in one plain sentence. Null when something is unknown.
String? describeLive(LiveFlow flow) {
  if (flow.home == null) return null;

  final isSunny = _isOn(flow.production);
  final isDischarging = _isOn(flow.batteryDischarge);
  if (_isOn(flow.gridImport)) {
    if (isSunny) return 'Il sole non basta: una parte arriva dalla rete.';
    if (isDischarging) return 'La batteria non basta: una parte arriva dalla rete.';
    return 'La casa sta usando energia dalla rete.';
  }
  if (_isOn(flow.gridExport)) return 'C\'è più sole di quanto serve: il resto va alla rete.';
  if (_isOn(flow.batteryCharge)) return 'Il sole copre la casa e carica la batteria.';
  if (isDischarging) {
    return isSunny ? 'Il sole e la batteria coprono la casa.' : 'La batteria sta alimentando la casa.';
  }
  return isSunny ? 'Il sole copre tutti i consumi.' : null;
}

String? describeBattery(LiveFlow flow) => switch ((flow.batteryCharge, flow.batteryDischarge)) {
      (final charge?, _) when _isOn(charge) => 'si carica',
      (_, final discharge?) when _isOn(discharge) => 'si scarica',
      (_?, _?) => 'ferma',
      _ => null,
    };

String? describeGrid(LiveFlow flow) => switch ((flow.gridImport, flow.gridExport)) {
      (final bought?, _) when _isOn(bought) => 'stai comprando',
      (_, final sold?) when _isOn(sold) => 'stai vendendo',
      (_?, _?) => 'nessuno scambio',
      _ => null,
    };

bool _isOn(double? kw) => (kw ?? 0) > _noiseKw;
