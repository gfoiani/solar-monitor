import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/energy/shares.dart';

void main() {
  test('percentages that would add up to 99 add up to 100', () {
    // 28.4, 28.4 and 43.2: each rounded alone gives 28 + 28 + 43.
    final shares = Shares.of(kept: [2.7, 2.7], left: 4.1)!;

    expect(shares.keptTotal, 57);
    expect(shares.kept, [29, 28]);
    expect(shares.left, 43);
  });

  test('percentages that would add up to 101 add up to 100', () {
    // 33.5, 33.5 and 33: each rounded alone gives 34 + 34 + 33.
    final shares = Shares.of(kept: [33.5, 33.5], left: 33)!;

    expect(shares.keptTotal, 67);
    expect(shares.kept, [34, 33]);
    expect(shares.left, 33);
  });

  test('the point left over goes to the part that loses more', () {
    expect(Shares.of(kept: [20.2, 30.7], left: 49.1)!.kept, [20, 31]);
  });

  test('whole percentages stay as they are', () {
    final shares = Shares.of(kept: [0.57, 0.29], left: 0.14)!;

    expect(shares.kept, [57, 29]);
    expect(shares.left, 14);
  });

  test('an empty part stays at zero', () {
    final shares = Shares.of(kept: [0, 2.7], left: 4.1)!;

    expect(shares.kept, [0, 40]);
    expect(Shares.of(kept: [1, 1], left: 0)!.left, 0);
  });

  test('without energy there are no percentages', () {
    expect(Shares.of(kept: [0, 0], left: 0), isNull);
  });

  test('the parts always add up, and none is a whole point away from the truth', () {
    for (var a = 0; a <= 40; a++) {
      for (var b = 0; b <= 40; b++) {
        for (var c = 0; c <= 40; c += 3) {
          if (a + b + c == 0) continue;
          final shares = Shares.of(kept: [a / 10, b / 10], left: c / 10)!;
          final parts = [...shares.kept, shares.left];
          expect(parts.reduce((x, y) => x + y), 100, reason: '$a $b $c');
          expect(shares.kept.reduce((x, y) => x + y), shares.keptTotal, reason: '$a $b $c');
          for (final (index, value) in [a, b, c].indexed) {
            expect((parts[index] - value * 100 / (a + b + c)).abs(), lessThan(1), reason: '$a $b $c');
          }
        }
      }
    }
  });
}
