import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/live_flow.dart';
import 'package:solar_monitor/features/today/live_summary.dart';

LiveFlow _flow({double sun = 0, double bought = 0, double sold = 0, double charge = 0, double discharge = 0}) =>
    LiveFlow(
      production: sun,
      gridImport: bought,
      gridExport: sold,
      batteryCharge: charge,
      batteryDischarge: discharge,
    );

void main() {
  test('describes each situation in one sentence', () {
    expect(describeLive(_flow(bought: 1)), 'La casa sta usando energia dalla rete.');
    expect(describeLive(_flow(sun: 1, bought: 1)), 'Il sole non basta: una parte arriva dalla rete.');
    expect(describeLive(_flow(discharge: 1, bought: 1)), 'La batteria non basta: una parte arriva dalla rete.');
    expect(describeLive(_flow(sun: 3, sold: 1)), 'C\'è più sole di quanto serve: il resto va alla rete.');
    expect(describeLive(_flow(sun: 3, charge: 1)), 'Il sole copre la casa e carica la batteria.');
    expect(describeLive(_flow(sun: 1, discharge: 1)), 'Il sole e la batteria coprono la casa.');
    expect(describeLive(_flow(discharge: 1)), 'La batteria sta alimentando la casa.');
    expect(describeLive(_flow(sun: 1)), 'Il sole copre tutti i consumi.');
  });

  test('ignores meter noise', () {
    expect(describeLive(_flow(sun: 1, bought: 0.02)), 'Il sole copre tutti i consumi.');
  });

  test('says nothing when a value is unknown', () {
    expect(describeLive(const LiveFlow(production: 1)), isNull);
  });
}
