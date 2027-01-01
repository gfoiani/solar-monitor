import 'package:material_ui/material_ui.dart';

import 'format.dart';

final class SharePart {
  const SharePart({required this.label, required this.kwh, required this.color});

  final String label;
  final double kwh;
  final Color color;
}

/// One whole split into parts. Every part is named with its amount below the bar, so that
/// color is never the only clue.
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.parts});

  final List<SharePart> parts;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0.0, (sum, p) => sum + p.kwh);
    final visible = parts.where((p) => p.kwh > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        for (final part in parts) _Legend(part: part, ratio: total > 0 ? part.kwh / total : null),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.part, required this.ratio});

  final SharePart part;
  final double? ratio;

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
                          formats.percent(ratio),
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
