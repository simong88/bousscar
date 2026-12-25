import 'package:flutter/material.dart';

/// Couleurs propres à la boussole, en plus du thème Material.
class CompassColors extends ThemeExtension<CompassColors> {
  const CompassColors({
    required this.dial,
    required this.ink,
    required this.faint,
    required this.north,
    required this.treasure,
  });

  final Color dial;
  final Color ink;
  final Color faint;
  final Color north;
  final Color treasure;

  static const light = CompassColors(
    dial: Color(0xFFFFFFFF),
    ink: Color(0xFF10302F),
    faint: Color(0xFF7D9594),
    north: Color(0xFFC8202F),
    treasure: Color(0xFFD98A00),
  );

  static const dark = CompassColors(
    dial: Color(0xFF14302F),
    ink: Color(0xFFE9F3F1),
    faint: Color(0xFF7C9A97),
    north: Color(0xFFFF6B6B),
    treasure: Color(0xFFFFC043),
  );

  static CompassColors of(BuildContext context) =>
      Theme.of(context).extension<CompassColors>()!;

  @override
  CompassColors copyWith() => this;

  @override
  CompassColors lerp(CompassColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

ThemeData buildTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0F5C59),
    brightness: brightness,
    surface: light ? const Color(0xFFEEF4F3) : const Color(0xFF0B1F1E),
  );
  return ThemeData(
    colorScheme: scheme,
    extensions: [light ? CompassColors.light : CompassColors.dark],
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
  );
}
