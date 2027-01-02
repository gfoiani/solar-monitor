import 'package:material_ui/material_ui.dart';

const _barHeight = 10.0;
const _fadedAlpha = 0.35;

/// One line of a comparison: a name, its amount and a bar as long as its part of the
/// longest one.
class BarRow extends StatelessWidget {
  const BarRow({
    super.key,
    required this.label,
    required this.value,
    required this.part,
    required this.color,
    this.note,
    this.change,
    this.icon,
    this.isFaded = false,
  });

  final String label;
  final String value;

  /// From 0 to 1.
  final double part;
  final Color color;

  /// Said after the name, less prominent.
  final String? note;

  /// Said after the amount, in a column of its own.
  final String? change;
  final Widget? icon;
  final bool isFaded;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final (note, change, icon) = (this.note, this.change, this.icon);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            // With large text the amount moves below the name.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(label, style: isFaded ? null : const TextStyle(fontWeight: FontWeight.w600)),
                    if (note != null) Text(note, style: muted),
                    ?icon,
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    if (change != null)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 56),
                        child: Text(change, textAlign: TextAlign.end, style: muted),
                      ),
                  ],
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: part.clamp(0, 1),
                child: SizedBox(
                  height: _barHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isFaded ? color.withValues(alpha: _fadedAlpha) : color,
                      borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
