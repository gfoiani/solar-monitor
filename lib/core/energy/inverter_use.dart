import 'dart:math';

import 'energy_summary.dart';

/// What the inverter of the battery draws on average, in kW: about the same when it is idle and
/// when it charges or gives back, losses included. FoxESS does not report it over a period. Worked
/// out from its powers on 24 days across 2026: 1.19 kWh a day, from 0.95 to 1.54.
const inverterKw = 0.05;
const inverterKwhPerDay = inverterKw * Duration.hoursPerDay;

/// The part of the consumption of [energy] that the inverter used for itself, in kWh, while it was
/// [on]. FoxESS reports only zeros while it is off, which a longer step hides: a month with some
/// days off counts as whole.
double inverterUse(EnergySummary energy, {required Duration on}) {
  final isOff = [
    energy.gridImport,
    energy.gridExport,
    energy.batteryCharge,
    energy.batteryDischarge,
  ].every((flow) => flow == 0);
  return isOff ? 0 : min(energy.consumption, inverterKw * on.inMinutes / Duration.minutesPerHour);
}
