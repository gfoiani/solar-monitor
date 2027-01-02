import 'package:material_ui/material_ui.dart';

import '../core/energy/shares.dart';
import 'format.dart';

final class SharePart {
  const SharePart({required this.label, required this.kwh, required this.color});

  final String label;
  final double kwh;
  final Color color;
}

/// One whole split into parts: those that were kept, which the headline counts together, and
/// what is left. Every part is named with its amount below the bar, so that color is never
/// the only clue.
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.headline, required this.kept, required this.left});

  /// Follows the percentage of the [kept] parts.
  final String headline;
  final List<SharePart> kept;
  final SharePart left;

  @override
  Widget build(BuildContext context) {
    final parts = [...kept, left];
    final shares = Shares.of(kept: [for (final part in kept) part.kwh], left: left.kwh);
    final total = parts.fold(0.0, (sum, p) => sum + p.kwh);
    final visible = parts.where((p) => p.kwh > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Headline(percent: shares?.keptTotal, text: headline),
        if (visible.isNotEmpty)
          ExcludeSemantics(
            child: SizedBox(
              height: 28,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 2,
                children: [
                  for (final part in visible)
                    Expanded(
                      // Flex takes whole numbers: thousandths are finer than a pixel.
                      flex: (part.kwh / total * 1000).ceil(),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: part.color, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        for (final (index, part) in kept.indexed) _Legend(part: part, percent: shares?.kept[index]),
        _Legend(part: left, percent: shares?.left),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.percent, required this.text});

  final int? percent;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        children: [
          Text(
            Formats.of(context).wholePercent(percent),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(text),
        ],
      ),
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.part, required this.percent});

  final SharePart part;
  final int? percent;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          spacing: 8,
          children: [
            LegendDot(color: part.color),
            // With large text the amount moves below the name.
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(part.label),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(formats.kwh(part.kwh), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 48),
                        child: Text(
                          formats.wholePercent(percent),
                          textAlign: TextAlign.end,
                          style: TextStyle(color: muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, this.isFilled = true});

  final Color color;

  /// Only the outline stands for something that is not shown.
  final bool isFilled;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 12,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: isFilled ? color : null,
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}
