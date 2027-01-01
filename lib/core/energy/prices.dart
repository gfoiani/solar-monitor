import 'period.dart';

/// Average energy prices per kWh, as read on the bill and in its currency.
final class EnergyPrices {
  const EnergyPrices({required this.buy, required this.sell});

  final double buy;
  final double sell;
}

/// Prices that hold from the month of [from] on.
final class PriceEntry {
  PriceEntry({required DateTime from, required this.prices}) : from = DateTime(from.year, from.month);

  final DateTime from;
  final EnergyPrices prices;
}

/// How the prices changed over time, oldest first. Each one holds until the next, and the
/// last one until another is added.
///
/// They change by month, as bills do: this way the months of a year always add up to it.
final class PriceList {
  PriceList._(Iterable<PriceEntry> entries) : entries = List.unmodifiable(entries);

  PriceList.single(EnergyPrices prices) : this._([PriceEntry(from: firstDataDate, prices: prices)]);

  /// Null without entries. The first one also covers everything before it; of two for the
  /// same month the last given wins.
  static PriceList? of(Iterable<PriceEntry> entries) {
    final byMonth = {for (final entry in entries) entry.from: entry};
    if (byMonth.isEmpty) return null;
    final sorted = byMonth.values.toList()..sort((a, b) => a.from.compareTo(b.from));
    return PriceList._([PriceEntry(from: firstDataDate, prices: sorted.first.prices), ...sorted.skip(1)]);
  }

  /// Never empty.
  final List<PriceEntry> entries;

  EnergyPrices at(DateTime moment) =>
      entries.lastWhere((e) => !e.from.isAfter(moment), orElse: () => entries.first).prices;

  /// Takes the place of the entry of the same month, if there is one.
  PriceList withEntry(PriceEntry entry) => of([...entries, entry])!;

  /// Null when nothing is left.
  PriceList? without(PriceEntry entry) => of(entries.where((e) => e.from != entry.from));

  /// Where [entry] stops holding, or null for the last one.
  DateTime? endOf(PriceEntry entry) => entries.where((e) => e.from.isAfter(entry.from)).firstOrNull?.from;
}
