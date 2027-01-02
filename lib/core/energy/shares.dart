/// A whole split into percentages without decimals that always add up to 100. Rounding each
/// part alone can give 99 or 101.
final class Shares {
  const Shares._({required this.keptTotal, required this.kept});

  /// The big number of a card: what the [kept] parts make together.
  final int keptTotal;
  final List<int> kept;

  int get left => 100 - keptTotal;

  /// Null when there is nothing to split. The total of the [kept] parts and what is [left]
  /// are rounded as usual. The points that are then missing among the kept parts go to those
  /// that rounding down would cut the most.
  static Shares? of({required List<double> kept, required double left}) {
    final keptSum = kept.fold(0.0, (sum, part) => sum + part);
    final whole = keptSum + left;
    if (whole <= 0) return null;

    final keptTotal = (keptSum / whole * 100).round();
    final exact = [for (final part in kept) part / whole * 100];
    final floors = [for (final value in exact) (value + _tolerance).floor()];
    final missing = keptTotal - floors.fold<int>(0, (sum, value) => sum + value);

    double cut(int index) => exact[index] - floors[index];
    final byCut = [for (var i = 0; i < kept.length; i++) i]
      ..sort((a, b) {
        final difference = cut(b) - cut(a);
        // Equal parts keep their order.
        return difference.abs() < _tolerance ? a - b : difference.sign.toInt();
      });
    final raised = byCut.take(missing).toSet();
    return Shares._(
      keptTotal: keptTotal,
      kept: [for (final (index, value) in floors.indexed) raised.contains(index) ? value + 1 : value],
    );
  }
}

// 0.29 * 100 is 28.999999999999996.
const _tolerance = 1e-9;
