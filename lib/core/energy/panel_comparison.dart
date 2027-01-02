// A panel this much below the middle one is worth a look. On the real plant the panels
// stay within a tenth over a year, and a fifth in December, when shadows are long.
const weakPanelFrom = 0.25;

// Below this, in kWh for the panel in the middle, a cloud passing by is enough to tell
// panels apart.
const _enoughKwh = 5.0;

final class PanelEnergy {
  const PanelEnergy({required this.name, required this.kwh});

  static List<PanelEnergy> listFromJson(List<Map<String, dynamic>> json) => List.unmodifiable([
    for (final item in json)
      if (item case {'name': final String name})
        PanelEnergy(
          name: name,
          kwh: switch (item['kwh']) {
            final num kwh => kwh.toDouble(),
            _ => null,
          },
        ),
  ]);

  /// The position that SolarEdge gives it, like 1.0.5.
  final String name;
  final double? kwh;

  Map<String, Object?> toJson() => {'name': name, 'kwh': kwh};
}

final class ComparedPanel {
  const ComparedPanel({required this.name, required this.kwh, required this.difference});

  final String name;
  final double? kwh;

  /// From the panel in the middle, as a part of it: -0.1 is a tenth less.
  final double? difference;

  /// Rounded as it is shown, so that two panels both at -25% are not told apart.
  bool get isWeak => ((difference ?? 0) * 100).round() <= -(weakPanelFrom * 100).round();
}

/// The panels of a plant next to each other, over the same period.
final class PanelComparison {
  const PanelComparison._(this.panels);

  /// From the best to the worst. Those nobody reported come last.
  final List<ComparedPanel> panels;

  int get weakCount => panels.where((p) => p.isWeak).length;

  /// Those without data. They can be the broken ones.
  int get unknownCount => panels.where((p) => p.kwh == null).length;

  /// Null when there is too little to compare. The median, unlike the average, does not
  /// move when one panel stops.
  static PanelComparison? of(List<PanelEnergy> panels) {
    final known = [for (final panel in panels) ?panel.kwh]..sort();
    if (known.length < 2) return null;
    final half = known.length ~/ 2;
    final median = known.length.isOdd ? known[half] : (known[half - 1] + known[half]) / 2;
    if (median < _enoughKwh) return null;

    final sorted = [...panels]..sort((a, b) => (b.kwh ?? -1).compareTo(a.kwh ?? -1));
    return PanelComparison._(
      List.unmodifiable([
        for (final PanelEnergy(:name, :kwh) in sorted)
          ComparedPanel(name: name, kwh: kwh, difference: kwh == null ? null : kwh / median - 1),
      ]),
    );
  }
}
