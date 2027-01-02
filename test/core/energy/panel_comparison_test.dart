import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/panel_comparison.dart';

List<PanelEnergy> _panels(List<double?> energies) => [
  for (final (i, kwh) in energies.indexed) PanelEnergy(name: '1.${i + 1}', kwh: kwh),
];

void main() {
  test('measures every panel against the one in the middle, best first', () {
    final comparison = PanelComparison.of(_panels([90, 110, 100]))!;

    expect(comparison.panels.map((p) => p.name), ['1.2', '1.3', '1.1']);
    expect(comparison.panels.map((p) => p.difference), [closeTo(0.1, 1e-9), 0, closeTo(-0.1, 1e-9)]);
    expect(comparison.weakCount, 0);
  });

  test('one dead panel does not move the middle', () {
    final comparison = PanelComparison.of(_panels([100, 100, 0, 100]))!;

    expect(comparison.panels.last.difference, -1);
    expect(comparison.panels.last.isWeak, isTrue);
    expect(comparison.weakCount, 1);
  });

  test('a panel is weak from a quarter less', () {
    final comparison = PanelComparison.of(_panels([100, 100, 100, 76, 75]))!;

    expect(comparison.panels.where((p) => p.isWeak).map((p) => p.name), ['1.5']);
  });

  test('with an even number of panels the middle is between two', () {
    final comparison = PanelComparison.of(_panels([80, 120]))!;

    expect(comparison.panels.first.difference, closeTo(0.2, 1e-9));
  });

  test('a panel nobody reported goes last and is not called weak', () {
    final comparison = PanelComparison.of(_panels([null, 100, 90]))!;

    expect(comparison.panels.last.name, '1.1');
    expect(comparison.panels.last.difference, isNull);
    expect(comparison.weakCount, 0);
    expect(comparison.unknownCount, 1);
  });

  test('what is shown as a quarter less is weak', () {
    expect(PanelComparison.of(_panels([100, 100, 75.4]))!.weakCount, 1, reason: '-24.6% is shown as -25%');
    expect(PanelComparison.of(_panels([100, 100, 75.6]))!.weakCount, 0);
  });

  test('says nothing with too little energy or fewer than two panels', () {
    expect(PanelComparison.of(_panels([0.5, 0.4, 0.1])), isNull);
    expect(PanelComparison.of(_panels([100, null])), isNull);
    expect(PanelComparison.of(const []), isNull);
  });
}
