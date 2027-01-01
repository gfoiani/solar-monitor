import 'package:material_ui/material_ui.dart';

/// One number with its name. The color sits on the icon, never on the text.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.note,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final note = this.note;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 6,
            children: [
              Icon(icon, size: 20, color: color),
              Flexible(
                child: Text(label, style: text.bodyMedium?.copyWith(color: muted)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
          if (note != null && note.isNotEmpty) Text(note, style: text.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );
  }
}

/// Lays tiles out two by two.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 18,
    children: [
      for (var i = 0; i < tiles.length; i += 2)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(child: tiles[i]),
            if (i + 1 < tiles.length) Expanded(child: tiles[i + 1]),
          ],
        ),
    ],
  );
}
