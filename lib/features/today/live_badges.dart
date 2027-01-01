import 'package:material_ui/material_ui.dart';

import '../../core/energy/live_flow.dart';
import '../../shared/energy_colors.dart';
import 'live_summary.dart';

const _circleSize = 52.0;

// Dark enough to stand out on every color of the circles, in both themes.
const _ink = Color(0xFF1A1A1A);

/// The state of the plant at a glance: are the panels working, and who feeds the house.
/// What is unknown gets no badge: a grey one would look like "off".
class LiveBadges extends StatelessWidget {
  const LiveBadges({super.key, required this.flow});

  final LiveFlow flow;

  @override
  Widget build(BuildContext context) {
    final colors = EnergyColors.of(context);
    final badges = [
      switch (panelsOf(flow)) {
        PanelsState.producing => _Badge(
            label: 'Pannelli in produzione',
            icon: Icons.wb_sunny,
            colors: [colors.sun],
          ),
        PanelsState.idle => const _Badge(label: 'Pannelli fermi', icon: Icons.wb_sunny_outlined),
        null => null,
      },
      switch (supplyOf(flow)) {
        SupplyState.own => _Badge(label: 'Autoconsumo', icon: Icons.eco, colors: [colors.battery]),
        SupplyState.mixed => _Badge(
            label: 'Autoconsumo e rete',
            icon: Icons.electrical_services,
            colors: [colors.battery, colors.grid],
          ),
        SupplyState.grid => _Badge(
            label: 'Prelievo dalla rete',
            icon: Icons.electrical_services,
            colors: [colors.grid],
          ),
        null => null,
      },
    ].nonNulls.toList();
    if (badges.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: badges),
    );
  }
}

/// A colored circle with its meaning beside it, so that color never speaks alone.
/// Two [colors] split the circle in half; none leaves it empty, for something that is off.
class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.icon, this.colors = const []});

  final String label;
  final IconData icon;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isOff = colors.isEmpty;
    return Row(
      spacing: 14,
      children: [
        Container(
          width: _circleSize,
          height: _circleSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: isOff ? Border.all(color: scheme.outline, width: 2) : null,
            gradient: isOff
                ? null
                : LinearGradient(colors: [colors.first, colors.last], stops: const [0.5, 0.5]),
          ),
          child: Icon(icon, size: 30, color: isOff ? scheme.onSurfaceVariant : _ink),
        ),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isOff ? scheme.onSurfaceVariant : null,
                ),
          ),
        ),
      ],
    );
  }
}
