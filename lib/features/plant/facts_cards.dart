import 'package:material_ui/material_ui.dart';

import '../../core/api/fox_ess/battery_plant.dart';
import '../../core/api/solar_edge/solar_plant.dart';
import '../../shared/format.dart';
import '../../shared/section_card.dart';

class SolarCard extends StatelessWidget {
  const SolarCard({super.key, required this.plant});

  final SolarPlant plant;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final co2 = plant.co2SavedKg;
    return SectionCard(
      title: texts.panels,
      child: Column(
        children: [
          _Fact(texts.installedPower, formats.exactKw(plant.peakPowerKw)),
          _Fact(texts.installedOn, formats.date(plant.installedOn)),
          _Fact(texts.panels, _countOf(plant.panelCount, plant.panelModel)),
          if (plant.inverters.isEmpty) _Fact(texts.inverter, null),
          for (final (:model, :powerKw) in plant.inverters) _Fact(texts.inverter, _withPower(model, powerKw, formats)),
          _Fact(texts.co2Saved, co2 == null ? null : '${formats.number(co2, 0)} kg'),
        ],
      ),
    );
  }
}

class BatteryCard extends StatelessWidget {
  const BatteryCard({super.key, required this.plant});

  final BatteryPlant plant;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final texts = formats.texts;
    final cycles = plant.cycles;
    return SectionCard(
      title: texts.battery,
      child: Column(
        children: [
          _Fact(texts.capacity, formats.exactKwh(plant.capacityKwh)),
          _Fact(texts.modules, _countOf(plant.moduleCount, plant.moduleModel)),
          _Fact(texts.inverter, _withPower(plant.inverterModel, plant.inverterPowerKw, formats)),
          _Fact(texts.cycles, cycles == null ? null : formats.number(cycles.toDouble(), 0)),
          _Fact(texts.minCharge, formats.wholePercent(plant.minChargePercent)),
        ],
      ),
    );
  }
}

String? _countOf(int? count, String? model) {
  final parts = [if (count != null) '$count', ?model];
  return parts.isEmpty ? null : parts.join(' × ');
}

String? _withPower(String? model, double? kw, Formats formats) {
  final parts = [?model, if (kw != null) formats.exactKw(kw)];
  return parts.isEmpty ? null : parts.join(', ');
}

/// A name with its value, or the sign that nobody said it.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        // A long model, or large text, moves below the name.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Text(value ?? Formats.of(context).texts.unknown, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ),
  );
}
