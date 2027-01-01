import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/live_flow.dart';
import 'package:solar_monitor/features/today/live_summary.dart';

import '../l10n/formats.dart';

LiveFlow _flow({double sun = 0, double bought = 0, double sold = 0, double charge = 0, double discharge = 0}) =>
    LiveFlow(production: sun, gridImport: bought, gridExport: sold, batteryCharge: charge, batteryDischarge: discharge);

final _texts = formatsIn('it').texts;

void main() {
  test('describes each situation in one sentence', () {
    expect(describeLive(_flow(bought: 1), _texts), 'La casa sta usando energia dalla rete.');
    expect(describeLive(_flow(sun: 1, bought: 1), _texts), 'Il sole non basta: una parte arriva dalla rete.');
    expect(describeLive(_flow(discharge: 1, bought: 1), _texts), 'La batteria non basta: una parte arriva dalla rete.');
    expect(describeLive(_flow(sun: 3, sold: 1), _texts), 'C\'è più sole di quanto serve: il resto va alla rete.');
    expect(describeLive(_flow(sun: 3, charge: 1), _texts), 'Il sole copre la casa e carica la batteria.');
    expect(describeLive(_flow(sun: 1, discharge: 1), _texts), 'Il sole e la batteria coprono la casa.');
    expect(describeLive(_flow(discharge: 1), _texts), 'La batteria sta alimentando la casa.');
    expect(describeLive(_flow(sun: 1), _texts), 'Il sole copre tutti i consumi.');
  });

  test('ignores meter noise', () {
    expect(describeLive(_flow(sun: 1, bought: 0.02), _texts), 'Il sole copre tutti i consumi.');
  });

  test('says nothing when a value is unknown', () {
    expect(describeLive(const LiveFlow(production: 1), _texts), isNull);
  });

  test('the panels are on, off or unknown', () {
    expect(panelsOf(_flow(sun: 1)), PanelsState.producing);
    expect(panelsOf(_flow(sun: 0.02)), PanelsState.idle);
    expect(panelsOf(const LiveFlow()), isNull);
  });

  test('the house runs on its own energy, on the grid, or on both', () {
    expect(supplyOf(_flow(sun: 2)), SupplyState.own);
    expect(supplyOf(_flow(discharge: 1)), SupplyState.own);
    expect(supplyOf(_flow(sun: 3, sold: 1)), SupplyState.own);
    expect(supplyOf(_flow(sun: 1, bought: 0.02)), SupplyState.own);
    expect(supplyOf(_flow(bought: 1)), SupplyState.grid);
    expect(supplyOf(_flow(sun: 1, bought: 1)), SupplyState.mixed);
    expect(supplyOf(_flow(discharge: 1, bought: 1)), SupplyState.mixed);
  });

  test('a battery that charges from the grid is no help to the house', () {
    expect(supplyOf(_flow(bought: 3, charge: 2)), SupplyState.grid);
  });

  test('without the grid meter the supply is unknown, not its own', () {
    expect(supplyOf(const LiveFlow(production: 2)), isNull);
  });
}
