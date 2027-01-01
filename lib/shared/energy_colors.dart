import 'package:material_ui/material_ui.dart';

/// One color for each source of energy, the same on every screen. The sets were checked
/// for color blindness and contrast on [surface]; change them only together.
final class EnergyColors {
  const EnergyColors._({
    required this.surface,
    required this.sun,
    required this.battery,
    required this.grid,
    required this.home,
    required this.gridLine,
  });

  static const _light = EnergyColors._(
    surface: Color(0xFFFFFFFF),
    sun: Color(0xFFF2A600),
    battery: Color(0xFF00B894),
    grid: Color(0xFF257DE0),
    home: Color(0xFF6A4CE2),
    gridLine: Color(0xFFE6E4DF),
  );
  static const _dark = EnergyColors._(
    surface: Color(0xFF191919),
    sun: Color(0xFFD28E05),
    battery: Color(0xFF00A888),
    grid: Color(0xFF338CED),
    home: Color(0xFF9887EF),
    gridLine: Color(0xFF333333),
  );

  static EnergyColors of(BuildContext context) => _for(Theme.of(context).brightness);
  static EnergyColors _for(Brightness brightness) => brightness == Brightness.light ? _light : _dark;

  final Color surface;
  final Color sun;
  final Color battery;
  final Color grid;
  final Color home;
  final Color gridLine;
}

ThemeData appTheme(Brightness brightness) {
  final colors = EnergyColors._for(brightness);
  final isLight = brightness == Brightness.light;
  final background = isLight ? const Color(0xFFF5F3EE) : const Color(0xFF0E0E0E);
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFFB87A00), brightness: brightness);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(backgroundColor: background, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), errorMaxLines: 3, helperMaxLines: 4),
  );
}
