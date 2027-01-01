import '../../core/energy/live_flow.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/format.dart';

// Below this, in kW, a reading is meter noise.
const _noiseKw = 0.05;

/// What the plant is doing, in one plain sentence. Null when something is unknown.
String? describeLive(LiveFlow flow, AppLocalizations texts) {
  if (flow.home == null) return null;

  final isSunny = _isOn(flow.production);
  final isDischarging = _isOn(flow.batteryDischarge);
  if (_isOn(flow.gridImport)) {
    if (isSunny) return texts.sunNotEnough;
    if (isDischarging) return texts.batteryNotEnough;
    return texts.homeOnGrid;
  }
  if (_isOn(flow.gridExport)) return texts.sunToSpare;
  if (_isOn(flow.batteryCharge)) return texts.sunChargesBattery;
  if (isDischarging) {
    return isSunny ? texts.sunAndBattery : texts.homeOnBattery;
  }
  return isSunny ? texts.homeOnSun : null;
}

enum PanelsState { producing, idle }

/// Null when the production is unknown.
PanelsState? panelsOf(LiveFlow flow) => switch (flow.production) {
  null => null,
  final production => _isOn(production) ? PanelsState.producing : PanelsState.idle,
};

/// Where the house takes its energy: [own] is from the panels and the battery.
enum SupplyState { own, mixed, grid }

/// Null when the exchange with the grid is unknown.
SupplyState? supplyOf(LiveFlow flow) {
  final bought = flow.gridImport;
  if (bought == null) return null;
  if (!_isOn(bought)) return SupplyState.own;
  return _isOn(flow.production) || _isOn(flow.batteryDischarge) ? SupplyState.mixed : SupplyState.grid;
}

String? describeBattery(LiveFlow flow, AppLocalizations texts) => switch ((flow.batteryCharge, flow.batteryDischarge)) {
  (final charge?, _) when _isOn(charge) => texts.batteryCharging,
  (_, final discharge?) when _isOn(discharge) => texts.batteryDischarging,
  (_?, _?) => texts.batteryIdle,
  _ => null,
};

/// How much energy the battery holds. [capacity] is the nominal one, so the charge is rough.
String? describeCharge({required double? level, required double? capacity, required Formats formats}) =>
    switch ((level, capacity)) {
      (final level?, final capacity?) => formats.texts.batteryHolds(
        formats.number(capacity * level / 100, 1),
        formats.number(capacity, 1),
      ),
      (null, final capacity?) => formats.texts.batteryCapacity(formats.number(capacity, 1)),
      _ => null,
    };

String? describeGrid(LiveFlow flow, AppLocalizations texts) => switch ((flow.gridImport, flow.gridExport)) {
  (final bought?, _) when _isOn(bought) => texts.gridBuying,
  (_, final sold?) when _isOn(sold) => texts.gridSelling,
  (_?, _?) => texts.gridIdle,
  _ => null,
};

bool _isOn(double? kw) => (kw ?? 0) > _noiseKw;
